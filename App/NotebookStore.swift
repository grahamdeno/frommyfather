import Foundation
import NotebookCore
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
    /// Each copy waits for the one before it, so copies never overlap or finish out of order.
    @ObservationIgnored private var copyChain: Task<Void, Never>?
    /// iCloud's listing of the family folder, fetched once per launch before the folder can be claimed.
    @ObservationIgnored private var iCloudNames: Set<String>?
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
        return notebook.notes.contains { $0.audience == .private && !$0.isAnswer && $0.createdAt < start }
    }

    // MARK: Loading and saving

    private func load() {
        do {
            let loaded = try NotebookFile.loadWithFallback(from: fileURL)
            notebook = loaded.notebook
            if loaded.recovered {
                notice = Copy.Errors.recovered
                // Write the recovered notebook back at once, so the main file exists again.
                if (try? NotebookFile.save(notebook, to: fileURL)) == nil { loadError = Copy.Errors.cannotRead }
            }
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

    /// What a private note's cache holds: its title (as a labelled part) followed by its parts, as sealed.
    private static func openedForm(title: String?, parts: [NotePart]) -> [NotePart] {
        guard let title = cleanTitle(title) else { return parts }
        return [NotePart(label: NotePart.titleLabel, text: title)] + parts
    }

    private static func cleanTitle(_ title: String?) -> String? { Note.cleanTitle(title) }

    @discardableResult
    func add(
        kind: NoteKind = .free,
        audience: Audience,
        parts: [NotePart],
        title: String? = nil,
        replyTo: UUID? = nil,
        at date: Date = Date()
    ) -> Bool {
        guard !Note.isBlank(parts) else { return false }
        let draft = Note(
            createdAt: Note.wholeSecond(date),
            kind: kind,
            audience: audience,
            parts: parts,
            replyTo: replyTo,
            timeZoneID: TimeZone.current.identifier,
            title: Self.cleanTitle(title)
        )
        return commit(text: Self.openedForm(title: title, parts: parts)) { notebook in
            let stored = try self.prepare(draft, notebook: &notebook)
            notebook.notes.append(stored)
            return stored.id
        }
    }

    /// Answers an earlier note. An answer to a private note is always private.
    @discardableResult
    func answer(_ original: Note, audience: Audience, text: String) -> Bool {
        let chosen = notebook.forcedAudience(forAnswerTo: original.id) ?? audience
        return add(audience: chosen, parts: [NotePart(text: text)], replyTo: original.id)
    }

    /// The answers to a note, oldest first.
    func answers(to note: Note) -> [Note] {
        notebook.notes.filter { $0.replyTo == note.id }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Notes that aren't answers, newest first.
    var originalsNewestFirst: [Note] {
        notebook.notes.filter { !$0.isAnswer }.sorted { $0.createdAt > $1.createdAt }
    }

    func toggleKeep(_ id: UUID) {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }) else { return }
        let before = notebook
        notebook.notes[index].kept = notebook.notes[index].isKept ? nil : true
        if !persist() {
            notebook = before
            saveError = Copy.Errors.cannotSave
        }
    }

    @discardableResult
    func update(_ id: UUID, audience: Audience, parts: [NotePart], title: String? = nil) -> Bool {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }), !Note.isBlank(parts) else { return false }
        var draft = notebook.notes[index]
        // An answer to a private note stays private.
        draft.audience = notebook.forcedAudience(forAnswerTo: draft.replyTo) ?? audience
        draft.parts = parts
        draft.title = draft.isAnswer ? nil : Self.cleanTitle(title)
        draft.editedAt = Note.wholeSecond(Date())
        return commit(text: Self.openedForm(title: draft.title, parts: parts)) { notebook in
            let stored = try self.prepare(draft, notebook: &notebook)
            notebook.notes[index] = stored
            // A note that becomes private seals its For them answers in the same save, so none stays readable.
            if stored.audience == .private {
                for answer in notebook.openAnswers(to: stored.id) {
                    guard let answerIndex = notebook.notes.firstIndex(where: { $0.id == answer.id }) else { continue }
                    var sealedAnswer = answer
                    sealedAnswer.audience = .private
                    let sealed = try self.prepare(sealedAnswer, notebook: &notebook)
                    notebook.notes[answerIndex] = sealed
                }
            }
            return stored.id
        }
    }

    /// Returns false, changes nothing, and sets `saveError` if the deletion could not be saved.
    @discardableResult
    func delete(_ id: UUID) -> Bool {
        let before = notebook
        // Deleting a note deletes its answers too.
        notebook = notebook.removing(id)
        guard persist() else {
            notebook = before
            saveError = Copy.Errors.cannotDelete
            return false
        }
        saveError = nil
        opened[id] = nil
        if returnedID == id { returnedID = nil }
        return true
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

    /// The sealer for saving a private note, following NotebookCore's tested `KeyRule`: a new key only when no sealed
    /// note exists; otherwise only the key that sealed them.
    private func sealerForWriting(_ notebook: inout Notebook) throws -> Sealer {
        guard let notebookID = notebook.notebookID else { throw KeyProblem.waitingForKeychain }
        let loaded = try KeyStore.load(notebookID: notebookID)
        let decision = KeyRule.decide(
            storedFingerprint: notebook.keyFingerprint,
            hasSealedNotes: notebook.hasSealedNotes,
            loadedFingerprint: loaded.map(Sealer.fingerprint(of:))
        )
        switch decision {
        case .use(let adopt):
            guard let key = loaded else { throw KeyProblem.waitingForKeychain }
            if adopt { notebook.keyFingerprint = Sealer.fingerprint(of: key) }
            return Sealer(keyData: key)
        case .create:
            let key = try KeyStore.create(Sealer.newKeyData(), notebookID: notebookID)
            notebook.keyFingerprint = Sealer.fingerprint(of: key)
            return Sealer(keyData: key)
        case .waitingForKeychain:
            throw KeyProblem.waitingForKeychain
        case .mismatch:
            throw KeyProblem.mismatch
        }
    }

    /// The sealer for reading. Never creates a key.
    private func sealerForReading() -> Sealer? {
        guard let notebookID = notebook.notebookID, let key = try? KeyStore.load(notebookID: notebookID) else { return nil }
        if let expected = notebook.keyFingerprint, expected != Sealer.fingerprint(of: key) { return nil }
        return Sealer(keyData: key)
    }

    /// True when private notes exist but none can be opened with the key on this phone.
    private var privateNotesUnreadable: Bool {
        guard let first = notebook.notes.first(where: { $0.audience == .private }), let sealed = first.sealed else { return false }
        guard let sealer = sealerForReading() else { return true }
        return (try? sealer.open(sealed)) == nil
    }

    // MARK: Reading

    /// The text of a note, or nil for a private note while private notes are locked (or its key is missing).
    func parts(of note: Note) -> [NotePart]? {
        guard note.audience == .private else { return note.parts }
        return openedPrivate(note).map { NoteSealing.split($0).parts }
    }

    /// The title of a note, if it has one and can be read.
    func title(of note: Note) -> String? {
        guard note.audience == .private else { return note.title }
        return openedPrivate(note).flatMap { NoteSealing.split($0).title }
    }

    private func openedPrivate(_ note: Note) -> [NotePart]? {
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
        if privateUnlocked, privateNotesUnreadable {
            unlockMessage = Copy.Private.keyMissing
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

    /// Copies For them notes to the family folder. Each copy waits for the previous one and then writes the
    /// notebook as it is at that moment, so the folder always ends at the latest state.
    func exportNow() async {
        let previous = copyChain
        let task = Task { @MainActor [weak self] in
            await previous?.value
            await self?.runCopy()
        }
        copyChain = task
        await task.value
    }

    private func runCopy() async {
        guard loadError == nil, let id = notebook.notebookID else { return }
        if iCloudNames == nil {
            // iOS needs the container opened (off the main thread) before it can be listed.
            if await copier.openContainer() {
                iCloudNames = await ICloudListing.names(in: notebook.familyFolderName)
            }
        }
        let files = FamilyExport.files(for: notebook)
        let result = await copier.write(files, notebookID: id, subfolder: notebook.familyFolderName, iCloudNames: iCloudNames)
        lastExport = result
        if let data = try? JSONEncoder().encode(result) {
            defaults.set(data, forKey: Self.lastExportKey)
        }
    }

    /// When the family folder belongs to an earlier notebook: keep those files untouched and copy this notebook into
    /// its own folder inside the app's folder, named for the month it started.
    func keepBothFolders(now: Date = Date()) async {
        var name = "Notebook from " + now.formatted(.dateTime.month(.wide).year())
        if let current = notebook.familyFolderName, current.hasPrefix(name) {
            // Keep both again in the same month: the next free name.
            let number = Int(current.dropFirst(name.count).trimmingCharacters(in: .whitespaces)) ?? 1
            name += " \(number + 1)"
        }
        notebook.familyFolderName = name
        iCloudNames = nil
        guard persist() else {
            notebook.familyFolderName = nil
            saveError = Copy.Errors.cannotSave
            return
        }
        await exportNow()
    }
}
