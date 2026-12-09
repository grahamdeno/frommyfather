import Foundation
import KeptCore
import LocalAuthentication
import Observation

/// The app's single source of truth: the notebook on disk, private-note sealing, the note that came back, and the
/// family copy.
@MainActor
@Observable
final class NotebookStore {
    private(set) var notebook = Notebook()
    private(set) var returnedID: UUID?
    private(set) var privateUnlocked = false
    private(set) var lastExport: FamilyFolder.Result?
    private(set) var loadError: String?
    /// Shown inside the write sheet when a note could not be saved; says why.
    private(set) var saveError: String?
    /// A one-time notice on Home, for example after recovering the previous copy of the notebook.
    private(set) var notice: String?
    private(set) var unlockMessage: String?

    private let fileURL: URL
    private let defaults: UserDefaults
    private let copier = FamilyCopier()
    @ObservationIgnored private var opened: [UUID: [NotePart]] = [:]
    @ObservationIgnored private var exportTask: Task<Void, Never>?
    /// True at launch and after the app went to the background. Face ID briefly makes the app inactive, and that
    /// must not swap the note that came back.
    @ObservationIgnored private var needsReturn = true

    static let lastExportKey = "lastFamilyExport"

    enum KeyProblem: Error {
        case waitingForKeychain
        case mismatch
    }

    init(fileURL: URL? = nil, defaults: UserDefaults = .standard) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? support.appendingPathComponent("Notebook/notebook.json")
        self.defaults = defaults
        load()
        if let data = defaults.data(forKey: Self.lastExportKey) {
            lastExport = try? JSONDecoder().decode(FamilyFolder.Result.self, from: data)
        }
    }

    var hasStarted: Bool { notebook.familyName != nil }

    var notesNewestFirst: [Note] { notebook.notes.sorted { $0.createdAt > $1.createdAt } }

    /// The note that came back this visit, read live so an edit shows at once.
    var returned: Note? {
        guard let returnedID else { return nil }
        return notebook.notes.first { $0.id == returnedID }
    }

    /// True when only private notes could come back, and they are locked.
    func privateNotesWaiting(now: Date = Date()) -> Bool {
        guard !privateUnlocked else { return false }
        let start = Calendar.current.startOfDay(for: now)
        return notebook.notes.contains { $0.audience == .private && $0.createdAt < start }
    }

    // MARK: Loading and saving

    private func load() {
        do {
            let loaded = try NotebookFile.loadWithFallback(from: fileURL)
            notebook = loaded.notebook
            if loaded.recovered { notice = Copy.Errors.recovered }
        } catch NotebookFileError.newerSchema {
            loadError = Copy.Errors.newerSchema
        } catch {
            loadError = Copy.Errors.cannotRead
        }
    }

    /// Saves to disk. Returns false if the save fails. Never saves over a file this version could not read.
    @discardableResult
    private func persist() -> Bool {
        guard loadError == nil else { return false }
        do {
            try NotebookFile.save(notebook, to: fileURL)
        } catch {
            return false
        }
        scheduleExport()
        return true
    }

    func start(familyName: String) {
        if notebook.notebookID == nil { notebook.notebookID = UUID() }
        notebook.familyName = familyName.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func setFamilyName(_ name: String) {
        notebook.familyName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func dismissNotice() { notice = nil }
    func clearSaveError() { saveError = nil }

    // MARK: Writing

    @discardableResult
    func add(kind: NoteKind, audience: Audience, parts: [NotePart], at date: Date = Date()) -> Bool {
        guard !Note.isBlank(parts) else { return false }
        let draft = Note(
            createdAt: Note.wholeSecond(date),
            kind: kind,
            audience: audience,
            parts: parts,
            timeZoneID: TimeZone.current.identifier
        )
        return commit(text: parts) { notebook in
            let stored = try self.prepare(draft, notebook: &notebook)
            notebook.notes.append(stored)
            return stored.id
        }
    }

    @discardableResult
    func update(_ id: UUID, audience: Audience, parts: [NotePart]) -> Bool {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }), !Note.isBlank(parts) else { return false }
        var draft = notebook.notes[index]
        draft.audience = audience
        draft.parts = parts
        draft.editedAt = Note.wholeSecond(Date())
        return commit(text: parts) { notebook in
            let stored = try self.prepare(draft, notebook: &notebook)
            notebook.notes[index] = stored
            return stored.id
        }
    }

    func delete(_ id: UUID) {
        let before = notebook
        notebook.notes.removeAll { $0.id == id }
        if persist() {
            opened[id] = nil
            if returnedID == id { returnedID = nil }
        } else {
            notebook = before
            saveError = Copy.Errors.cannotSave
        }
    }

    /// Applies a change and saves; if either step fails, nothing changes and `saveError` says why. The screen never
    /// shows a note that isn't on disk.
    private func commit(text: [NotePart], _ change: (inout Notebook) throws -> UUID) -> Bool {
        let before = notebook
        var next = notebook
        let id: UUID
        do {
            id = try change(&next)
        } catch KeyProblem.waitingForKeychain {
            saveError = Copy.Errors.keyWaiting
            return false
        } catch KeyProblem.mismatch {
            saveError = Copy.Errors.keyMismatch
            return false
        } catch {
            saveError = Copy.Errors.cannotSeal
            return false
        }
        notebook = next
        guard persist() else {
            notebook = before
            saveError = Copy.Errors.cannotSave
            return false
        }
        saveError = nil
        if let note = notebook.notes.first(where: { $0.id == id }) {
            opened[id] = note.audience == .private ? text : nil
        }
        return true
    }

    private func prepare(_ draft: Note, notebook: inout Notebook) throws -> Note {
        guard draft.audience == .private else { return try NoteSealing.prepare(draft, with: nil) }
        return try NoteSealing.prepare(draft, with: sealerForWriting(&notebook))
    }

    /// The sealer for saving a private note. Creates the key only when this notebook has never had one and holds no
    /// sealed notes; otherwise loads it and checks it is the same key.
    private func sealerForWriting(_ notebook: inout Notebook) throws -> Sealer {
        if let key = try KeyStore.load() {
            let fingerprint = Sealer.fingerprint(of: key)
            if let expected = notebook.keyFingerprint {
                guard expected == fingerprint else { throw KeyProblem.mismatch }
            } else {
                guard !notebook.hasSealedNotes else { throw KeyProblem.mismatch }
                notebook.keyFingerprint = fingerprint
            }
            return Sealer(keyData: key)
        }
        guard notebook.keyFingerprint == nil, !notebook.hasSealedNotes else { throw KeyProblem.waitingForKeychain }
        let key = try KeyStore.create(Sealer.newKeyData())
        notebook.keyFingerprint = Sealer.fingerprint(of: key)
        return Sealer(keyData: key)
    }

    /// The sealer for reading. Never creates a key.
    private func sealerForReading() -> Sealer? {
        guard let key = try? KeyStore.load() else { return nil }
        if let expected = notebook.keyFingerprint, expected != Sealer.fingerprint(of: key) { return nil }
        return Sealer(keyData: key)
    }

    // MARK: Reading

    /// The text of a note, or nil for a private note while private notes are locked (or its key is missing).
    func parts(of note: Note) -> [NotePart]? {
        guard note.audience == .private else { return note.parts }
        guard privateUnlocked else { return nil }
        if let cached = opened[note.id] { return cached }
        guard let sealed = note.sealed, let sealer = sealerForReading(), let parts = try? sealer.open(sealed) else {
            return nil
        }
        opened[note.id] = parts
        return parts
    }

    func unlockPrivate() async {
        unlockMessage = nil
        let context = LAContext()
        context.localizedCancelTitle = Copy.Private.cancel
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            unlockMessage = Copy.Private.noPasscode
            return
        }
        do {
            privateUnlocked = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: Copy.Private.reason)
        } catch {
            privateUnlocked = false
        }
        if privateUnlocked, returnedID == nil {
            chooseReturn()
        }
    }

    func lockPrivate() {
        privateUnlocked = false
        opened.removeAll()
    }

    // MARK: Coming back

    func didEnterBackground() {
        needsReturn = true
        lockPrivate()
    }

    /// Called when the app becomes active. Picks a past note once per visit and records that it came back.
    func becameActive(now: Date = Date()) {
        guard needsReturn else { return }
        needsReturn = false
        chooseReturn(now: now)
    }

    func chooseReturn(now: Date = Date()) {
        guard let pick = Returns.pick(from: notebook.notes, now: now, privateUnlocked: privateUnlocked),
              let index = notebook.notes.firstIndex(where: { $0.id == pick.id }) else {
            returnedID = nil
            return
        }
        notebook.notes[index].lastReturnedAt = Note.wholeSecond(now)
        returnedID = pick.id
        persist()
    }

    // MARK: Family copy

    private func scheduleExport() {
        exportTask?.cancel()
        exportTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await self?.exportNow()
        }
    }

    /// Copies For them notes to the family folder. Copies run one at a time, in the order asked.
    func exportNow() async {
        guard loadError == nil, let id = notebook.notebookID else { return }
        let files = FamilyExport.files(for: notebook)
        let result = await copier.write(files, notebookID: id)
        lastExport = result
        if let data = try? JSONEncoder().encode(result) {
            defaults.set(data, forKey: Self.lastExportKey)
        }
    }
}
