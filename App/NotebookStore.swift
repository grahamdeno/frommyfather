import Foundation
import NotebookCore
import LocalAuthentication
import Observation
import UIKit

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
    /// Goes up each time private notes lock because the app left the screen. An open sheet holding private writing
    /// compares it with the value it opened at, and covers its text until private notes are unlocked again.
    private(set) var lockEpoch = 0
    /// True once, after the first Keep ever, so the screen can say once what Keep does.
    private(set) var keepTip = false
    private(set) var legacyContactAdded = false
    /// The app lock: when on, opening the app asks for Face ID (or the passcode), and that also unlocks private notes.
    private(set) var appLockEnabled = false
    /// True while the app lock is up. Starts true when the lock is on, and comes back each time the app leaves the screen.
    private(set) var appLocked = false
    @ObservationIgnored private var autoPromptedAt: Int?
    private(set) var appLockMessage: String?
    /// Brief confirmation on Today after a save.
    private(set) var savedBanner = false
    /// A note waiting out the undo window. Hidden from lists and the family copy until the window ends.
    private(set) var pendingDeleteIDs: Set<UUID> = []
    private(set) var pendingDeleteMessage: String?
    /// An unsaved draft discarded from Cancel. Held in memory so Undo discard can restore it.
    private(set) var discardedDraft: DiscardedDraft?
    /// The year named on the once-a-year check-in, or nil when the banner is hidden.
    private(set) var annualCheckInYear: Int?
    /// Offered once after the first saved note, never on Welcome.
    private(set) var showLockOffer = false
    /// Settings asks Family to open the preview after the sheet closes.
    var openFamilyFromSettings = false
    /// Set with `openFamilyFromSettings` so Family opens the Read it as they will preview itself.
    var familyPreviewRequested = false
    /// After Undo discard, Today reopens the writing sheet.
    private(set) var reopenDiscardedWrite = false
    /// After Undo discard of an answer, Today reopens that answer sheet.
    private(set) var reopenDiscardedAnswerID: UUID?
    /// Writing brought back by Undo discard, handed straight to the reopened sheet in memory.
    @ObservationIgnored private var restoredDraft: DiscardedDraft?
    /// How long Undo stays offered after a delete or a discard.
    static let undoWindow: Duration = .seconds(10)

    private let fileURL: URL
    private let defaults: UserDefaults
    private let copier = FamilyCopier()
    @ObservationIgnored private var opened: [UUID: [NotePart]] = [:]
    @ObservationIgnored private var exportTask: Task<Void, Never>?
    /// Each copy waits for the one before it, so copies never overlap or finish out of order.
    @ObservationIgnored private var copyChain: Task<Void, Never>?
    /// iCloud's listing of the family folder, fetched once per launch before the folder can be claimed.
    @ObservationIgnored private var iCloudNames: Set<String>?
    @ObservationIgnored private var draftTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var pendingDeleteTask: Task<Void, Never>?
    @ObservationIgnored private var discardedDraftTask: Task<Void, Never>?
    @ObservationIgnored private var savedBannerTask: Task<Void, Never>?
    /// Screenshot demo notes stay in memory and are never written over a real notebook. Demo mode also writes no
    /// drafts, no family copy and no widget snapshot. It exists only in Debug builds (ScreenshotSeed).
    @ObservationIgnored private(set) var screenshotDemo = false

    static let lastExportKey = "lastFamilyExport"
    static let keepExplainedKey = "keepExplained"
    static let legacyContactKey = "legacyContactAdded"
    static let appLockKey = "appLockEnabled"
    static let annualCheckInDismissedKey = "annualCheckInDismissedYear"
    static let lockOfferShownKey = "lockOfferShown"

    enum KeyProblem: Error {
        case waitingForKeychain
        case mismatch
    }

    init(fileURL: URL? = nil, defaults: UserDefaults = .standard) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? support.appendingPathComponent("Notebook/notebook.json")
        self.defaults = defaults
        load()
        // Booklet and backup files from an earlier run never linger.
        ExportFiles.sweep()
        if ScreenshotSeed.isEnabled {
            screenshotDemo = true
            notebook = Notebook()
            ScreenshotSeed.apply(to: &notebook)
        }
        if let data = defaults.data(forKey: Self.lastExportKey) {
            lastExport = try? JSONDecoder().decode(FamilyFolder.Result.self, from: data)
        }
        legacyContactAdded = defaults.bool(forKey: Self.legacyContactKey)
        appLockEnabled = defaults.bool(forKey: Self.appLockKey)
        appLocked = appLockEnabled
        refreshAnnualCheckIn()
    }

    private var draftsURL: URL { fileURL.deletingLastPathComponent().appendingPathComponent("drafts.json") }

    var hasStarted: Bool { notebook.familyName != nil }

    var notesNewestFirst: [Note] { visibleNotes.sorted { $0.createdAt > $1.createdAt } }

    /// Notes still in the notebook, minus any waiting out a delete undo window.
    var visibleNotes: [Note] {
        notebook.notes.filter { !pendingDeleteIDs.contains($0.id) }
    }

    var notebookForExport: Notebook {
        var copy = notebook
        copy.notes = visibleNotes
        return copy
    }

    var forThemCount: Int {
        visibleNotes.filter { $0.audience == .forThem && !$0.isAnswer && !Note.isBlank($0.parts) }.count
    }

    var hasUnfinishedNewDraft: Bool {
        switch draft("new") {
        case .none: return false
        case .locked, .ready: return true
        }
    }

    /// The note that came back this visit, read live so an edit shows at once.
    var returned: Note? {
        guard let returnedID else { return nil }
        return visibleNotes.first { $0.id == returnedID }
    }

    /// True when only private notes could come back, and they are locked.
    func privateNotesWaiting(now: Date = Date()) -> Bool {
        guard !privateUnlocked else { return false }
        let start = Calendar.current.startOfDay(for: now)
        return visibleNotes.contains { $0.audience == .private && !$0.isAnswer && $0.createdAt < start }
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
        if screenshotDemo { return true }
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
            createdAt: Note.clampedCreationDate(date),
            kind: kind,
            audience: audience,
            parts: parts,
            replyTo: replyTo,
            timeZoneID: TimeZone.current.identifier,
            title: Self.cleanTitle(title)
        )
        let ok = commit(text: Self.openedForm(title: title, parts: parts)) { notebook in
            let stored = try self.prepare(draft, notebook: &notebook)
            notebook.notes.append(stored)
            return stored.id
        }
        if ok {
            markSaved()
            offerLockAfterFirstNote()
        }
        return ok
    }

    /// Answers an earlier note. An answer to a private note is always private.
    @discardableResult
    func answer(_ original: Note, audience: Audience, text: String) -> Bool {
        let chosen = notebook.forcedAudience(forAnswerTo: original.id) ?? audience
        return add(audience: chosen, parts: [NotePart(text: text)], replyTo: original.id)
    }

    /// The answers to a note, oldest first.
    func answers(to note: Note) -> [Note] {
        visibleNotes.filter { $0.replyTo == note.id }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Notes that aren't answers, newest first.
    var originalsNewestFirst: [Note] {
        visibleNotes.filter { !$0.isAnswer }.sorted { $0.createdAt > $1.createdAt }
    }

    func toggleKeep(_ id: UUID) {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }) else { return }
        let before = notebook
        notebook.notes[index].kept = notebook.notes[index].isKept ? nil : true
        if !persist() {
            notebook = before
            saveError = Copy.Errors.cannotSave
            return
        }
        if notebook.notes[index].isKept, !defaults.bool(forKey: Self.keepExplainedKey) {
            defaults.set(true, forKey: Self.keepExplainedKey)
            keepTip = true
        }
    }

    func setLegacyContactAdded(_ added: Bool) {
        legacyContactAdded = added
        defaults.set(added, forKey: Self.legacyContactKey)
    }

    /// Notes (not answers) written today, newest first.
    func writtenToday(now: Date = Date()) -> [Note] {
        originalsNewestFirst.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: now) }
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
        let saved = commit(text: Self.openedForm(title: draft.title, parts: parts)) { notebook in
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
        if saved, notebook.notes.first(where: { $0.id == id })?.audience == .private {
            let answerIDs = notebook.notes.filter { $0.replyTo == id }.map { "edit." + $0.id.uuidString }
            sealDrafts(["answer." + id.uuidString] + answerIDs)
        }
        if saved {
            markSaved()
            // A note changed to Only me must leave the widget's snapshot at once.
            WidgetBridge.publish(from: self)
        }
        return saved
    }

    /// Changes a note's creation date, for a scanned journal entry filed under the day it was written.
    @discardableResult
    func setCreatedAt(_ id: UUID, to date: Date, now: Date = Date()) -> Bool {
        guard let index = notebook.notes.firstIndex(where: { $0.id == id }) else { return false }
        let before = notebook
        notebook.notes[index].createdAt = Note.clampedCreationDate(date, now: now)
        guard persist() else {
            notebook = before
            saveError = Copy.Errors.cannotSave
            return false
        }
        return true
    }

    /// Hides a note (and its answers) and starts a short undo window. Permanent removal happens when the window
    /// ends, or when the app leaves the screen. Returns false if the note is missing.
    @discardableResult
    func delete(_ id: UUID) -> Bool {
        commitPendingDelete()
        guard notebook.notes.contains(where: { $0.id == id }) else { return false }
        var ids: Set<UUID> = [id]
        for answer in notebook.notes where answer.replyTo == id { ids.insert(answer.id) }
        pendingDeleteIDs = ids
        pendingDeleteMessage = Copy.Notes.deleted
        Self.announce(Copy.Notes.deletedAnnouncement)
        if let returnedID, ids.contains(returnedID) { self.returnedID = nil }
        WidgetBridge.publish(from: self)
        pendingDeleteTask?.cancel()
        pendingDeleteTask = Task { [weak self] in
            try? await Task.sleep(for: Self.undoWindow)
            guard !Task.isCancelled else { return }
            self?.commitPendingDelete()
        }
        scheduleExport()
        return true
    }

    func undoDelete() {
        pendingDeleteTask?.cancel()
        pendingDeleteTask = nil
        pendingDeleteIDs = []
        pendingDeleteMessage = nil
        scheduleExport()
        showToday()
        WidgetBridge.publish(from: self)
    }

    /// Writes the pending deletion to disk. Called when the undo window ends or the app leaves the screen.
    func commitPendingDelete() {
        pendingDeleteTask?.cancel()
        pendingDeleteTask = nil
        let ids = pendingDeleteIDs
        pendingDeleteIDs = []
        pendingDeleteMessage = nil
        guard !ids.isEmpty else { return }
        let before = notebook
        for id in ids {
            notebook = notebook.removing(id)
            opened[id] = nil
            clearDraft("edit." + id.uuidString)
            clearDraft("answer." + id.uuidString)
        }
        guard persist() else {
            notebook = before
            saveError = Copy.Errors.cannotDelete
            pendingDeleteIDs = ids
            pendingDeleteMessage = Copy.Notes.deleted
            return
        }
        saveError = nil
    }

    /// Tells VoiceOver about a change it would not otherwise read, such as an Undo banner appearing.
    static func announce(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    func markSaved() {
        savedBanner = true
        Self.announce(Copy.Home.saved)
        savedBannerTask?.cancel()
        savedBannerTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            self?.savedBanner = false
        }
    }

    func dismissSavedBanner() { savedBanner = false }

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

    /// Face ID (or the passcode). Unlocks private notes, and the app too when the app lock is up.
    /// Always asks, even when the overall App Lock is off, so "Only me" stays locked on the devices.
    func unlockPrivate() async {
        unlockMessage = nil
        let context = LAContext()
        context.localizedCancelTitle = Copy.Private.cancel
        context.touchIDAuthenticationAllowableReuseDuration = 0
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if appLocked {
                // With no passcode on the phone the lock can't work, so the app opens rather than trapping the notes.
                // Private notes stay locked.
                appLocked = false
                notice = Copy.AppLock.noPasscode
                showToday()
            } else {
                unlockMessage = Copy.Private.noPasscode
            }
            return
        }
        let reason = appLocked ? Copy.AppLock.reason : Copy.Private.reason
        do {
            // A fresh context with no reuse window: unlocking private notes always prompts.
            privateUnlocked = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            privateUnlocked = false
        }
        if privateUnlocked, appLocked {
            appLocked = false
        }
        if privateUnlocked, privateNotesUnreadable {
            unlockMessage = Copy.Private.keyMissing
        }
        // Unlocking never swaps today's note; it only lets a private note come back when none has today.
        if privateUnlocked, returnedID == nil {
            showToday()
        }
    }

    func lockPrivate() {
        privateUnlocked = false
        opened.removeAll()
    }

    // MARK: Coming back

    func didEnterBackground() {
        commitPendingDelete()
        lockPrivate()
        lockEpoch += 1
        keepTip = false
        savedBanner = false
        if appLockEnabled { appLocked = true }
        discardedDraft = nil
        restoredDraft = nil
        discardedDraftTask?.cancel()
        WidgetBridge.publish(from: self)
    }

    /// Asks for Face ID once each time the app lock comes up (at launch and after each return). If the person
    /// cancels, it waits for them to tap Unlock rather than asking again.
    func promptForAppLockIfNeeded() async {
        guard appLocked, autoPromptedAt != lockEpoch else { return }
        autoPromptedAt = lockEpoch
        await unlockPrivate()
    }

    /// Turning the lock on asks for Face ID first, so it is only on when it can work. Turning it off needs no check:
    /// whoever turns it off is already in the app.
    func setAppLock(_ on: Bool) async {
        appLockMessage = nil
        guard on else {
            appLockEnabled = false
            appLocked = false
            defaults.set(false, forKey: Self.appLockKey)
            WidgetBridge.publish(from: self)
            return
        }
        let context = LAContext()
        context.localizedCancelTitle = Copy.Private.cancel
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            appLockMessage = Copy.AppLock.noPasscodeToTurnOn
            return
        }
        let confirmed = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: Copy.AppLock.turnOnReason)) ?? false
        guard confirmed else { return }
        appLockEnabled = true
        defaults.set(true, forKey: Self.appLockKey)
        showLockOffer = false
        defaults.set(true, forKey: Self.lockOfferShownKey)
        WidgetBridge.publish(from: self)
    }

    /// What the phone uses to unlock: Face ID, Touch ID, Optic ID or the passcode.
    var unlockMethodName: String {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "your passcode"
        }
    }

    /// Called whenever Today is on screen. One note a day: the first time Today shows on a given day a note is
    /// chosen and recorded; after that the same note stays until tomorrow.
    func showToday(now: Date = Date()) {
        // Nothing is chosen behind the app lock: the day's note is picked when Today is actually seen.
        guard loadError == nil, hasStarted, !appLocked else { return }
        if let chosen = Returns.today(from: visibleNotes, now: now) {
            returnedID = chosen.id
            refreshAnnualCheckIn()
            WidgetBridge.publish(from: self)
            return
        }
        guard let pick = Returns.pick(from: visibleNotes, now: now, privateUnlocked: privateUnlocked),
              let index = notebook.notes.firstIndex(where: { $0.id == pick.id }) else {
            returnedID = nil
            refreshAnnualCheckIn()
            WidgetBridge.publish(from: self)
            return
        }
        notebook.notes[index].lastReturnedAt = Note.wholeSecond(now)
        returnedID = pick.id
        persist()
        refreshAnnualCheckIn()
        WidgetBridge.publish(from: self)
    }

    /// Same-day notes from earlier years, for paging on Today.
    func anniversaryNotes(now: Date = Date()) -> [Note] {
        Returns.anniversaries(from: visibleNotes, now: now, privateUnlocked: privateUnlocked)
    }

    // MARK: Drafts

    /// Unsaved writing, kept on this phone so that closing the app never loses it. A private draft is sealed with the
    /// private-note key; if no key exists yet, it is kept only while the app is open. Drafts are never copied to the
    /// family folder and are not part of the notebook file.
    struct Draft: Codable {
        var audience: Audience
        var text: String?
        var title: String?
        var sealed: Data?
        /// The date the note will be filed under, when the writer chose one (a backdated or scanned page).
        var createdAt: Date?
        /// When the draft was last kept, for the "Continue your unfinished note" line on Today.
        var keptAt: Date?
    }

    enum DraftState {
        case none
        case ready(audience: Audience, text: String, title: String)
        case locked
    }

    private func readDrafts() -> [String: Draft] {
        guard let data = try? Data(contentsOf: draftsURL) else { return [:] }
        return (try? JSONDecoder().decode([String: Draft].self, from: data)) ?? [:]
    }

    private func writeDrafts(_ drafts: [String: Draft]) {
        guard !screenshotDemo else { return }
        if drafts.isEmpty {
            try? FileManager.default.removeItem(at: draftsURL)
            return
        }
        guard let data = try? JSONEncoder().encode(drafts) else { return }
        try? FileManager.default.createDirectory(at: draftsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: draftsURL, options: [.atomic, .completeFileProtection])
    }

    func draft(_ key: String) -> DraftState {
        guard let draft = readDrafts()[key] else { return .none }
        guard let sealed = draft.sealed else {
            return .ready(audience: draft.audience, text: draft.text ?? "", title: draft.title ?? "")
        }
        guard privateUnlocked else { return .locked }
        guard let sealer = sealerForReading(), let parts = try? sealer.open(sealed) else { return .none }
        let split = NoteSealing.split(parts)
        return .ready(audience: draft.audience, text: split.parts.first?.text ?? "", title: split.title ?? "")
    }

    /// The date a kept draft will be filed under, if the writer chose one.
    func draftDate(_ key: String) -> Date? { readDrafts()[key]?.createdAt }

    /// What Today may say about the unfinished new note, without its text: when it was last kept, its length, and
    /// whether it is private. Nil when there is no such draft.
    func newDraftSummary() -> (keptAt: Date?, words: Int?, isPrivate: Bool)? {
        guard let draft = readDrafts()["new"] else { return nil }
        if draft.sealed != nil || draft.audience == .private {
            return (draft.keptAt, nil, true)
        }
        let words = (draft.text ?? "").split { $0.isWhitespace || $0.isNewline }.count
        return (draft.keptAt, words, false)
    }

    /// True when a private draft could be kept on disk now (a private-note key exists on this phone).
    var canSealDrafts: Bool { sealerForReading() != nil }

    /// Keeps the draft for `key` shortly after the last change. Blank text clears it. `mustSeal` is true when the
    /// text came from, or answers, a note that is private on disk, whatever the audience picker says now.
    func keepDraft(
        _ key: String, audience: Audience, text: String, title: String, mustSeal: Bool = false, createdAt: Date? = nil
    ) {
        draftTasks[key]?.cancel()
        draftTasks[key] = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.storeDraft(key, audience: audience, text: text, title: title, mustSeal: mustSeal, createdAt: createdAt)
        }
    }

    /// Writes the draft at once, for example when the app is leaving the screen.
    func storeDraft(
        _ key: String, audience: Audience, text: String, title: String, mustSeal: Bool = false, createdAt: Date? = nil
    ) {
        draftTasks[key]?.cancel()
        draftTasks[key] = nil
        var drafts = readDrafts()
        let now = Date()
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            drafts[key] = nil
        } else if audience == .forThem && !mustSeal {
            drafts[key] = Draft(audience: .forThem, text: text, title: Note.cleanTitle(title), createdAt: createdAt, keptAt: now)
        } else if let sealer = sealerForReading(),
                  let sealed = try? sealer.seal(Self.openedForm(title: title, parts: [NotePart(text: text)])) {
            drafts[key] = Draft(audience: audience, sealed: sealed, createdAt: createdAt, keptAt: now)
        } else {
            // No key yet: never write private text in the clear. Drop any older version of this draft.
            drafts[key] = nil
        }
        writeDrafts(drafts)
    }

    /// Seals, or drops when no key can seal them, any readable drafts under these keys. Used when a note becomes
    /// private, so a draft answering it or editing one of its answers never stays on disk in the clear.
    private func sealDrafts(_ keys: [String]) {
        var drafts = readDrafts()
        var changed = false
        for key in keys {
            guard let draft = drafts[key], draft.sealed == nil else { continue }
            draftTasks[key]?.cancel()
            draftTasks[key] = nil
            changed = true
            let text = draft.text ?? ""
            if let sealer = sealerForReading(),
               let sealed = try? sealer.seal(Self.openedForm(title: draft.title, parts: [NotePart(text: text)])) {
                drafts[key] = Draft(audience: .private, sealed: sealed, createdAt: draft.createdAt, keptAt: draft.keptAt)
            } else {
                drafts[key] = nil
            }
        }
        if changed { writeDrafts(drafts) }
    }

    func clearDraft(_ key: String) {
        draftTasks[key]?.cancel()
        draftTasks[key] = nil
        var drafts = readDrafts()
        guard drafts[key] != nil else { return }
        drafts[key] = nil
        writeDrafts(drafts)
    }

    static func draftKey(editing: Note?) -> String { editing.map { "edit." + $0.id.uuidString } ?? "new" }
    static func draftKey(answering: Note) -> String { "answer." + answering.id.uuidString }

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
        guard loadError == nil, !screenshotDemo, let id = notebook.notebookID else { return }
        if iCloudNames == nil {
            // iOS needs the container opened (off the main thread) before it can be listed.
            if await copier.openContainer() {
                iCloudNames = await ICloudListing.names(in: notebook.familyFolderName)
            }
        }
        let files = FamilyExport.files(for: notebookForExport)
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

    // MARK: Discard undo, annual check-in, first-note lock offer

    /// Holds a discarded unsaved draft in memory, for Undo discard. It never touches the disk, so private text is
    /// never written in the clear; it is dropped when the window ends or the app leaves the screen. Edits of saved
    /// notes are not held: their Cancel asks first, and the saved note is unchanged.
    func holdDiscardedDraft(
        key: String,
        audience: Audience,
        text: String,
        title: String,
        createdAt: Date?,
        mustSeal: Bool
    ) {
        discardedDraftTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !key.hasPrefix("edit.") else {
            discardedDraft = nil
            return
        }
        discardedDraft = DiscardedDraft(
            key: key,
            audience: mustSeal ? .private : audience,
            text: text,
            title: Note.cleanTitle(title),
            createdAt: createdAt
        )
        Self.announce(Copy.Home.discardedAnnouncement)
        discardedDraftTask = Task { [weak self] in
            try? await Task.sleep(for: Self.undoWindow)
            guard !Task.isCancelled else { return }
            self?.discardedDraft = nil
        }
    }

    /// Brings the discarded writing back: the reopened sheet takes it from memory with its text, title, audience
    /// and chosen date.
    func undoDiscard() {
        discardedDraftTask?.cancel()
        discardedDraftTask = nil
        guard let held = discardedDraft else { return }
        discardedDraft = nil
        restoredDraft = held
        if held.key == "new" {
            reopenDiscardedWrite = true
        } else if held.key.hasPrefix("answer.") {
            let idText = String(held.key.dropFirst("answer.".count))
            reopenDiscardedAnswerID = UUID(uuidString: idText)
        }
    }

    /// The writing Undo discard brought back for this sheet, once.
    func takeRestoredDraft(for key: String) -> DiscardedDraft? {
        guard let held = restoredDraft, held.key == key else { return nil }
        restoredDraft = nil
        return held
    }

    func consumeReopenDiscardedWrite() {
        reopenDiscardedWrite = false
    }

    func consumeReopenDiscardedAnswer() {
        reopenDiscardedAnswerID = nil
    }

    func refreshAnnualCheckIn(now: Date = Date()) {
        let dismissed = defaults.object(forKey: Self.annualCheckInDismissedKey) as? Int
        annualCheckInYear = AnnualCheckIn.yearToReview(
            now: now,
            notes: visibleNotes,
            dismissedYear: dismissed
        )
    }

    func dismissAnnualCheckIn() {
        if let year = annualCheckInYear {
            defaults.set(year, forKey: Self.annualCheckInDismissedKey)
        }
        annualCheckInYear = nil
    }

    func offerLockAfterFirstNote() {
        guard !screenshotDemo else { return }
        guard !appLockEnabled else { return }
        guard !defaults.bool(forKey: Self.lockOfferShownKey) else { return }
        let originals = notebook.notes.filter { !$0.isAnswer }
        guard originals.count == 1 else { return }
        showLockOffer = true
    }

    func dismissLockOffer() {
        showLockOffer = false
        defaults.set(true, forKey: Self.lockOfferShownKey)
    }
}
