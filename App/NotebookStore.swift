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
    private(set) var returned: Note?
    private(set) var privateUnlocked = false
    private(set) var lastExport: FamilyFolder.Result?
    private(set) var loadError: String?
    private(set) var saveError: String?

    private let fileURL: URL
    private let defaults: UserDefaults
    @ObservationIgnored private var opened: [UUID: [NotePart]] = [:]
    @ObservationIgnored private var exportTask: Task<Void, Never>?
    /// True at launch and after the app went to the background. Face ID briefly makes the app inactive, and that
    /// must not swap the note that came back.
    @ObservationIgnored private var needsReturn = true

    static let lastExportKey = "lastFamilyExport"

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

    // MARK: Loading and saving

    private func load() {
        do {
            notebook = try NotebookFile.load(from: fileURL)
        } catch NotebookFileError.newerSchema {
            loadError = Copy.Errors.newerSchema
        } catch {
            loadError = Copy.Errors.cannotRead
        }
    }

    /// Never save over a file this version could not read.
    private func persist() {
        guard loadError == nil else { return }
        do {
            try NotebookFile.save(notebook, to: fileURL)
            saveError = nil
        } catch {
            saveError = Copy.Errors.cannotSave
        }
        scheduleExport()
    }

    func start(familyName: String) {
        notebook.familyName = familyName.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func setFamilyName(_ name: String) {
        notebook.familyName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    // MARK: Writing

    @discardableResult
    func add(kind: NoteKind, audience: Audience, parts: [NotePart], at date: Date = Date()) -> Bool {
        guard !Note.isBlank(parts) else { return false }
        var note = Note(createdAt: date, kind: kind, audience: audience, parts: parts)
        guard seal(&note) else { return false }
        notebook.notes.append(note)
        persist()
        return true
    }

    @discardableResult
    func update(_ id: UUID, audience: Audience, parts: [NotePart]) -> Bool {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }), !Note.isBlank(parts) else { return false }
        var note = notebook.notes[index]
        note.audience = audience
        note.parts = parts
        note.sealed = nil
        note.editedAt = Date()
        guard seal(&note) else { return false }
        notebook.notes[index] = note
        persist()
        return true
    }

    func delete(_ id: UUID) {
        notebook.notes.removeAll { $0.id == id }
        opened[id] = nil
        if returned?.id == id { returned = nil }
        persist()
    }

    /// Moves a private note's text into `sealed` and clears `parts`. Returns false if the key is unavailable,
    /// so a private note is never stored in the clear.
    private func seal(_ note: inout Note) -> Bool {
        guard note.audience == .private else {
            opened[note.id] = nil
            return true
        }
        do {
            let sealer = Sealer(keyData: try KeyStore.loadOrCreate())
            note.sealed = try sealer.seal(note.parts)
            opened[note.id] = note.parts
            note.parts = []
            return true
        } catch {
            saveError = Copy.Errors.cannotSeal
            return false
        }
    }

    // MARK: Reading

    /// The text of a note, or nil for a private note while private notes are locked.
    func parts(of note: Note) -> [NotePart]? {
        guard note.audience == .private else { return note.parts }
        guard privateUnlocked else { return nil }
        if let cached = opened[note.id] { return cached }
        guard let sealed = note.sealed,
              let key = try? KeyStore.loadOrCreate(),
              let parts = try? Sealer(keyData: key).open(sealed) else { return nil }
        opened[note.id] = parts
        return parts
    }

    func unlockPrivate() async {
        let context = LAContext()
        context.localizedCancelTitle = Copy.Private.cancel
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return }
        do {
            privateUnlocked = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: Copy.Private.reason)
        } catch {
            privateUnlocked = false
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
            returned = nil
            return
        }
        notebook.notes[index].lastReturnedAt = now
        returned = notebook.notes[index]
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

    func exportNow() async {
        guard loadError == nil else { return }
        let files = FamilyExport.files(for: notebook)
        let result = await Task.detached(priority: .utility) { FamilyFolder.write(files) }.value
        lastExport = result
        if let data = try? JSONEncoder().encode(result) {
            defaults.set(data, forKey: Self.lastExportKey)
        }
    }
}
