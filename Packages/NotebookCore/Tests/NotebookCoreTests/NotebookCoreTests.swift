import XCTest
@testable import NotebookCore

final class NotebookCoreTests: XCTestCase {
    var calendar: Calendar!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        calendar = cal
    }

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func note(_ text: String, _ created: Date, audience: Audience = .forThem, returned: Date? = nil) -> Note {
        Note(createdAt: created, kind: .free, audience: audience, parts: [NotePart(text: text)], lastReturnedAt: returned)
    }

    // MARK: Prompts

    func testEveningEndsWithTomorrow() {
        XCTAssertEqual(Prompts.evening.count, 4)
        XCTAssertEqual(Prompts.evening.last, "Tomorrow:")
        XCTAssertEqual(Prompts.blankParts(for: .evening).map(\.label), Prompts.evening)
    }

    func testFreeNoteHasOneUnlabelledPart() {
        XCTAssertEqual(Prompts.blankParts(for: .free), [NotePart(label: nil, text: "")])
    }

    func testBlankDetection() {
        XCTAssertTrue(Note.isBlank([NotePart(text: "  \n ")]))
        XCTAssertFalse(Note.isBlank([NotePart(text: ""), NotePart(text: "x")]))
    }

    // MARK: Returns

    func testNothingFromTodayComesBack() {
        let now = date(2026, 12, 9, 20)
        let notes = [note("today", date(2026, 12, 9, 7))]
        XCTAssertNil(Returns.pick(from: notes, now: now, privateUnlocked: true, calendar: calendar))
    }

    func testNeverReturnedComesFirstThenLongestAgo() {
        let now = date(2026, 12, 9)
        let a = note("a", date(2026, 1, 1), returned: date(2026, 12, 1))
        let b = note("b", date(2026, 6, 1), returned: nil)
        let c = note("c", date(2026, 3, 1), returned: date(2026, 11, 1))
        XCTAssertEqual(Returns.pick(from: [a, b, c], now: now, privateUnlocked: false, calendar: calendar)?.id, b.id)
        XCTAssertEqual(Returns.pick(from: [a, c], now: now, privateUnlocked: false, calendar: calendar)?.id, c.id)
    }

    func testTiesGoToOlderNote() {
        let now = date(2026, 12, 9)
        let older = note("older", date(2026, 1, 1))
        let newer = note("newer", date(2026, 2, 1))
        XCTAssertEqual(Returns.pick(from: [newer, older], now: now, privateUnlocked: false, calendar: calendar)?.id, older.id)
    }

    func testPrivateComesBackOnlyWhenUnlocked() {
        let now = date(2026, 12, 9)
        let secret = note("", date(2026, 1, 1), audience: .private)
        XCTAssertNil(Returns.pick(from: [secret], now: now, privateUnlocked: false, calendar: calendar))
        XCTAssertEqual(Returns.pick(from: [secret], now: now, privateUnlocked: true, calendar: calendar)?.id, secret.id)
    }

    // MARK: Sealer

    func testSealRoundTrip() throws {
        let sealer = Sealer(keyData: Sealer.newKeyData())
        let parts = [NotePart(label: "Where did you go wrong today?", text: "Short with the kids.")]
        let sealed = try sealer.seal(parts)
        XCTAssertFalse(String(decoding: sealed, as: UTF8.self).contains("Short with the kids"))
        XCTAssertEqual(try sealer.open(sealed), parts)
    }

    func testWrongKeyCannotOpen() throws {
        let sealed = try Sealer(keyData: Sealer.newKeyData()).seal([NotePart(text: "x")])
        XCTAssertThrowsError(try Sealer(keyData: Sealer.newKeyData()).open(sealed)) { error in
            XCTAssertEqual(error as? SealerError, .cannotOpen)
        }
    }

    // MARK: Family export

    func testPrivateNotesNeverExported() throws {
        let sealed = try Sealer(keyData: Sealer.newKeyData()).seal([NotePart(text: "PRIVATE-MARKER")])
        // A private note whose parts were (wrongly) left filled must still be excluded.
        var leaky = note("PRIVATE-MARKER", date(2026, 5, 1), audience: .private)
        leaky.sealed = sealed
        let shared = note("for the family", date(2026, 5, 2))
        let files = FamilyExport.files(for: Notebook(notes: [leaky, shared]), fallbackTimeZone: calendar.timeZone)
        for (_, contents) in files {
            XCTAssertFalse(contents.contains("PRIVATE-MARKER"))
        }
        XCTAssertTrue(files["Notes 2026.txt"]!.contains("for the family"))
    }

    func testOneFilePerYearOldestFirst() {
        let notes = [
            note("second", date(2026, 3, 1)),
            note("first", date(2026, 1, 1)),
            note("next year", date(2027, 1, 1))
        ]
        let files = FamilyExport.files(for: Notebook(notes: notes, familyName: "Alex"), fallbackTimeZone: calendar.timeZone)
        XCTAssertEqual(Set(files.keys), ["Read this first.txt", "Notes 2026.txt", "Notes 2027.txt"])
        let y2026 = files["Notes 2026.txt"]!
        XCTAssertTrue(y2026.hasPrefix("Alex, notes kept in 2026"))
        XCTAssertLessThan(y2026.range(of: "first")!.lowerBound, y2026.range(of: "second")!.lowerBound)
    }

    func testBlankNotesSkippedAndLabelsKept() {
        var evening = Note(createdAt: date(2026, 12, 8, 21), kind: .evening, audience: .forThem, parts: Prompts.blankParts(for: .evening))
        evening.parts[3].text = "Call Dad."
        let blank = note("   ", date(2026, 12, 8))
        let text = FamilyExport.files(for: Notebook(notes: [evening, blank]), fallbackTimeZone: calendar.timeZone)["Notes 2026.txt"]!
        XCTAssertTrue(text.contains("Evening\n\nTomorrow:\nCall Dad."))
        XCTAssertFalse(text.contains("Where did you go wrong today?"))
        XCTAssertEqual(text.components(separatedBy: "* * *").count - 1, 1)
    }

    func testEntryDateFormat() {
        let text = FamilyExport.entry(for: note("x", date(2026, 12, 9, 7)), fallbackTimeZone: calendar.timeZone, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(text.hasPrefix("Wednesday, December 9, 2026, 7:00 AM"))
    }

    func testReadmeAlwaysPresentAndMentionsPrivate() {
        let files = FamilyExport.files(for: Notebook(), fallbackTimeZone: calendar.timeZone)
        XCTAssertEqual(Array(files.keys), ["Read this first.txt"])
        let readme = files["Read this first.txt"]!
        XCTAssertTrue(readme.contains("Some notes were kept private and are not here. That was the writer's choice."))
        XCTAssertTrue(readme.contains("three years after it was opened"))
        XCTAssertTrue(readme.contains("Please copy this folder somewhere of your own."))
        XCTAssertFalse(readme.contains("themselves"))
    }

    // MARK: Notebook file

    func testNotebookRoundTripKeepsFutureFields() throws {
        let book = UUID()
        let parent = UUID()
        var n = note("x", date(2026, 12, 9))
        n.bookID = book
        n.replyTo = parent
        let decoded = try NotebookFile.decode(NotebookFile.encode(Notebook(notes: [n], familyName: "G")))
        XCTAssertEqual(decoded.notes.first?.bookID, book)
        XCTAssertEqual(decoded.notes.first?.replyTo, parent)
        XCTAssertEqual(decoded.familyName, "G")
    }

    func testNewerSchemaIsRefusedNotOverwritten() throws {
        let data = Data(#"{"schemaVersion":99,"notes":[]}"#.utf8)
        XCTAssertThrowsError(try NotebookFile.decode(data)) { error in
            XCTAssertEqual(error as? NotebookFileError, .newerSchema(99))
        }
    }

    func testMissingFileIsEmptyNotebook() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        XCTAssertEqual(try NotebookFile.load(from: url), Notebook())
    }

    func testSaveThenLoad() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("notebook.json")
        let nb = Notebook(notes: [note("x", date(2026, 12, 9))])
        try NotebookFile.save(nb, to: url)
        XCTAssertEqual(try NotebookFile.load(from: url), nb)
    }

    // MARK: Review 1 fixes

    func testExportUsesTheZoneTheNoteWasWrittenIn() {
        // 9 pm on 31 Dec 2026 in New York is 2 am on 1 Jan 2027 in UTC.
        var n = note("new year's eve", date(2026, 12, 31, 21))
        n.timeZoneID = "America/New_York"
        let files = FamilyExport.files(for: Notebook(notes: [n]), fallbackTimeZone: TimeZone(identifier: "UTC")!)
        XCTAssertNotNil(files["Notes 2026.txt"])
        XCTAssertNil(files["Notes 2027.txt"])
        XCTAssertTrue(files["Notes 2026.txt"]!.contains("Thursday, December 31, 2026, 9:00 PM"))
    }

    func testFingerprintIsStableAndKeySpecific() {
        let key = Sealer.newKeyData()
        XCTAssertEqual(Sealer.fingerprint(of: key), Sealer.fingerprint(of: key))
        XCTAssertNotEqual(Sealer.fingerprint(of: key), Sealer.fingerprint(of: Sealer.newKeyData()))
        XCTAssertEqual(Sealer.fingerprint(of: key).count, 64)
    }

    func testSealingClearsPrivateTextAndLeavesForThemAlone() throws {
        let sealer = Sealer(keyData: Sealer.newKeyData())
        let stored = try NoteSealing.prepare(note("secret", date(2026, 12, 9), audience: .private), with: sealer)
        XCTAssertTrue(stored.parts.isEmpty)
        XCTAssertEqual(try sealer.open(stored.sealed!), [NotePart(text: "secret")])
        let open = try NoteSealing.prepare(note("open", date(2026, 12, 9)), with: nil)
        XCTAssertEqual(open.parts, [NotePart(text: "open")])
        XCTAssertNil(open.sealed)
    }

    func testSealingWithoutAKeyFails() {
        XCTAssertThrowsError(try NoteSealing.prepare(note("s", date(2026, 12, 9), audience: .private), with: nil))
    }

    func testUnsealedPrivateNoteIsNeverWritten() {
        let leaky = note("readable", date(2026, 12, 9), audience: .private)
        XCTAssertThrowsError(try NotebookFile.encode(Notebook(notes: [leaky]))) { error in
            XCTAssertEqual(error as? NotebookFileError, .unsealedPrivateNote)
        }
    }

    func testSaveKeepsASecondCopyAndFallbackRecoversAndKeepsTheDamagedFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = folder.appendingPathComponent("notebook.json")
        let nb = Notebook(notes: [note("first", date(2026, 12, 8))])
        try NotebookFile.save(nb, to: url)
        XCTAssertEqual(NotebookFile.previousURL(for: url).lastPathComponent, "notebook.previous.json")
        XCTAssertEqual(try NotebookFile.load(from: NotebookFile.previousURL(for: url)), nb)
        try Data("damaged".utf8).write(to: url)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let loaded = try NotebookFile.loadWithFallback(from: url, now: now)
        XCTAssertTrue(loaded.recovered)
        XCTAssertEqual(loaded.notebook, nb)
        let damaged = NotebookFile.damagedURL(for: url, at: now)
        XCTAssertEqual(try Data(contentsOf: damaged), Data("damaged".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testMissingMainFileLoadsTheSecondCopy() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("notebook.json")
        let nb = Notebook(notes: [note("kept safe", date(2026, 12, 8))])
        try NotebookFile.save(nb, to: url)
        try FileManager.default.removeItem(at: url)
        let loaded = try NotebookFile.loadWithFallback(from: url)
        XCTAssertTrue(loaded.recovered)
        XCTAssertEqual(loaded.notebook, nb)
    }

    func testDeletedNoteLeavesBothCopies() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("notebook.json")
        try NotebookFile.save(Notebook(notes: [note("gone soon", date(2026, 12, 8))]), to: url)
        try NotebookFile.save(Notebook(), to: url)
        XCTAssertFalse(String(decoding: try Data(contentsOf: NotebookFile.previousURL(for: url)), as: UTF8.self).contains("gone soon"))
    }

    func testNewerSchemaThatCannotParseIsStillReportedAsNewer() {
        let data = Data(#"{"schemaVersion": 7, "notes": "a different shape"}"#.utf8)
        XCTAssertThrowsError(try NotebookFile.decode(data)) { error in
            XCTAssertEqual(error as? NotebookFileError, .newerSchema(7))
        }
    }

    func testPrivateNoteWithoutSealedTextIsNeverWritten() {
        var empty = note("", date(2026, 12, 9), audience: .private)
        empty.parts = []
        XCTAssertThrowsError(try NotebookFile.encode(Notebook(notes: [empty])))
    }

    // MARK: Folder ownership

    func testFolderOwnership() {
        let me = UUID(), other = UUID()
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: me, names: nil), .write)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: other, names: []), .otherNotebook)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: nil), .checking)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: []), .write)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: ["Read this first.txt"]), .write)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: ["Notes 2026.txt"]), .checking)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: [".Notes 2026.txt.icloud"]), .checking)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: [".frommyfather-notebook"]), .checking)
        XCTAssertEqual(FolderOwnership.decide(me: me, markerOwner: nil, names: ["..frommyfather-notebook.icloud"]), .checking)
    }

    func testYearFileNames() {
        XCTAssertTrue(FolderOwnership.isYearFile("Notes 2026.txt"))
        XCTAssertTrue(FolderOwnership.isYearFile(".Notes 2026.txt.icloud"))
        XCTAssertFalse(FolderOwnership.isYearFile("Read this first.txt"))
        XCTAssertFalse(FolderOwnership.isYearFile("Notes 2026 extra.txt"))
        XCTAssertFalse(FolderOwnership.isYearFile("my Notes 2026.txt"))
    }

    // MARK: Key rule

    func testKeyRule() {
        XCTAssertEqual(KeyRule.decide(storedFingerprint: nil, hasSealedNotes: false, loadedFingerprint: nil), .create)
        XCTAssertEqual(KeyRule.decide(storedFingerprint: "a", hasSealedNotes: false, loadedFingerprint: nil), .create)
        XCTAssertEqual(KeyRule.decide(storedFingerprint: "a", hasSealedNotes: true, loadedFingerprint: nil), .waitingForKeychain)
        XCTAssertEqual(KeyRule.decide(storedFingerprint: "a", hasSealedNotes: true, loadedFingerprint: "a"), .use(adopt: false))
        XCTAssertEqual(KeyRule.decide(storedFingerprint: "a", hasSealedNotes: true, loadedFingerprint: "b"), .mismatch)
        XCTAssertEqual(KeyRule.decide(storedFingerprint: "a", hasSealedNotes: false, loadedFingerprint: "b"), .use(adopt: true))
        XCTAssertEqual(KeyRule.decide(storedFingerprint: nil, hasSealedNotes: false, loadedFingerprint: "b"), .use(adopt: true))
    }

    func testNewerSchemaIsNotReplacedByTheSecondCopy() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("notebook.json")
        try NotebookFile.save(Notebook(), to: url)
        try Data(#"{"schemaVersion":99,"notes":[]}"#.utf8).write(to: url)
        XCTAssertThrowsError(try NotebookFile.loadWithFallback(from: url)) { error in
            XCTAssertEqual(error as? NotebookFileError, .newerSchema(99))
        }
    }

    func testNotebookIDAndFingerprintRoundTrip() throws {
        let id = UUID()
        let decoded = try NotebookFile.decode(NotebookFile.encode(Notebook(notebookID: id, keyFingerprint: "abc")))
        XCTAssertEqual(decoded.notebookID, id)
        XCTAssertEqual(decoded.keyFingerprint, "abc")
    }

    func testWholeSecond() {
        XCTAssertEqual(Note.wholeSecond(Date(timeIntervalSince1970: 1_000.75)).timeIntervalSince1970, 1_000)
    }

    // MARK: 1.0 writing changes

    func testLongNoteDetection() {
        XCTAssertFalse(Note.looksLong("One line."))
        XCTAssertFalse(Note.looksLong("One.\n\nTwo."))
        XCTAssertTrue(Note.looksLong("One.\n\nTwo.\n\nThree."))
        XCTAssertTrue(Note.looksLong(String(repeating: "a", count: 600)))
    }

    func testAnswersNeverComeBackOnTheirOwn() {
        let now = date(2026, 12, 9)
        let original = note("original", date(2026, 1, 1), returned: date(2026, 12, 1))
        var answer = note("answer", date(2026, 2, 1))
        answer.replyTo = original.id
        XCTAssertEqual(Returns.pick(from: [original, answer], now: now, privateUnlocked: true, calendar: calendar)?.id, original.id)
    }

    func testKeptNotesComeBackSooner() {
        let now = date(2026, 12, 9)
        var kept = note("kept", date(2026, 6, 1), returned: date(2026, 11, 20))
        kept.kept = true
        let plain = note("plain", date(2026, 1, 1), returned: date(2026, 11, 1))
        let shownLast = note("shown last", date(2026, 2, 1), returned: date(2026, 12, 8))
        // Kept counts as returned 14 days earlier (6 Nov instead of 20 Nov), so it beats only a note shown after 6 Nov.
        let plainLater = note("plain", date(2026, 1, 1), returned: date(2026, 11, 10))
        XCTAssertEqual(Returns.pick(from: [plainLater, kept, shownLast], now: now, privateUnlocked: false, calendar: calendar)?.id, kept.id)
        XCTAssertEqual(Returns.pick(from: [plain, kept, shownLast], now: now, privateUnlocked: false, calendar: calendar)?.id, plain.id)
        // Never-returned still goes first.
        let fresh = note("fresh", date(2026, 7, 1))
        XCTAssertEqual(Returns.pick(from: [plain, kept, fresh], now: now, privateUnlocked: false, calendar: calendar)?.id, fresh.id)
    }

    func testExportPutsAnswersUnderTheirNoteAndTitleFirst() {
        var original = note("Stay, and look up.", date(2026, 3, 1))
        original.title = "On staying"
        var answer = note("Better at it now.", date(2026, 9, 1))
        answer.replyTo = original.id
        var privateAnswer = note("PRIVATE-ANSWER", date(2026, 10, 1), audience: .private)
        privateAnswer.replyTo = original.id
        let text = FamilyExport.files(for: Notebook(notes: [original, answer, privateAnswer]), fallbackTimeZone: calendar.timeZone)["Notes 2026.txt"]!
        XCTAssertTrue(text.contains("On staying\n\nStay, and look up."))
        XCTAssertFalse(text.contains("ON STAYING"))
        XCTAssertTrue(text.contains("    Answered Tuesday, September 1, 2026, 9:00 AM:\n    Better at it now."))
        XCTAssertFalse(text.contains("PRIVATE-ANSWER"))
        XCTAssertEqual(text.components(separatedBy: "* * *").count - 1, 1)
    }

    func testAnswersToPrivateNotesAreNotExported() {
        let secret = note("", date(2026, 3, 1), audience: .private)
        var answer = note("ORPHAN-ANSWER", date(2026, 4, 1))
        answer.replyTo = secret.id
        let files = FamilyExport.files(for: Notebook(notes: [secret, answer]), fallbackTimeZone: calendar.timeZone)
        XCTAssertFalse(files.values.contains { $0.contains("ORPHAN-ANSWER") })
    }

    func testPrivateTitleIsSealedNotStored() throws {
        let sealer = Sealer(keyData: Sealer.newKeyData())
        var secret = note("body", date(2026, 12, 9), audience: .private)
        secret.title = "SECRET-TITLE"
        let stored = try NoteSealing.prepare(secret, with: sealer)
        XCTAssertNil(stored.title)
        let opened = NoteSealing.split(try sealer.open(stored.sealed!))
        XCTAssertEqual(opened.title, "SECRET-TITLE")
        XCTAssertEqual(opened.parts, [NotePart(text: "body")])
        XCTAssertFalse(String(decoding: try NotebookFile.encode(Notebook(notes: [stored])), as: UTF8.self).contains("SECRET-TITLE"))
    }

    func testPrivateNoteWithPlainTitleIsNeverWritten() {
        var leaky = note("", date(2026, 12, 9), audience: .private)
        leaky.parts = []
        leaky.sealed = Data([1])
        leaky.title = "visible"
        XCTAssertThrowsError(try NotebookFile.encode(Notebook(notes: [leaky])))
    }

    func testOldNotebookWithoutNewFieldsStillReads() throws {
        let json = #"{"schemaVersion":1,"notes":[{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","createdAt":"2026-12-09T13:00:00Z","kind":"morning","audience":"forThem","parts":[{"label":"What is ahead of you today, and how do you mean to meet it?","text":"Work."}]}]}"#
        let nb = try NotebookFile.decode(Data(json.utf8))
        XCTAssertEqual(nb.notes.first?.kind, .morning)
        XCTAssertNil(nb.notes.first?.title)
        XCTAssertFalse(nb.notes.first?.isKept ?? true)
    }

    // MARK: Review 5 fixes

    func testTheSameNoteNeverComesBackTwiceInARow() {
        let now = date(2026, 12, 9)
        var kept = note("kept", date(2026, 6, 1), returned: date(2026, 12, 8))
        kept.kept = true
        let other = note("other", date(2026, 1, 1), returned: date(2026, 12, 7))
        XCTAssertEqual(Returns.pick(from: [kept, other], now: now, privateUnlocked: false, calendar: calendar)?.id, other.id)
        // The only note can come back again.
        XCTAssertEqual(Returns.pick(from: [kept], now: now, privateUnlocked: false, calendar: calendar)?.id, kept.id)
    }

    func testAnswersToPrivateNotesAreForcedPrivate() {
        let secret = note("", date(2026, 3, 1), audience: .private)
        let open = note("open", date(2026, 3, 2))
        let nb = Notebook(notes: [secret, open])
        XCTAssertEqual(nb.forcedAudience(forAnswerTo: secret.id), .private)
        XCTAssertNil(nb.forcedAudience(forAnswerTo: open.id))
        XCTAssertNil(nb.forcedAudience(forAnswerTo: nil))
    }

    func testOpenAnswersToResealWhenANoteGoesPrivate() {
        let original = note("x", date(2026, 3, 1))
        var a1 = note("a1", date(2026, 3, 2)); a1.replyTo = original.id
        var a2 = note("", date(2026, 3, 3), audience: .private); a2.replyTo = original.id
        let ids = Notebook(notes: [original, a1, a2]).openAnswers(to: original.id).map(\.id)
        XCTAssertEqual(ids, [a1.id])
    }

    func testRemovingANoteRemovesItsAnswers() {
        let original = note("x", date(2026, 3, 1))
        var answer = note("a", date(2026, 3, 2)); answer.replyTo = original.id
        let other = note("other", date(2026, 3, 3))
        XCTAssertEqual(Notebook(notes: [original, answer, other]).removing(original.id).notes.map(\.id), [other.id])
        XCTAssertEqual(Notebook(notes: [original, answer, other]).removing(answer.id).notes.map(\.id), [original.id, other.id])
    }

    func testEmptyTitleIsNoTitle() {
        XCTAssertNil(Note.cleanTitle("   "))
        XCTAssertNil(Note.cleanTitle(nil))
        XCTAssertEqual(Note.cleanTitle("  On staying "), "On staying")
    }

    func testFilesAreWrittenAsTheCurrentVersion() throws {
        let decoded = try NotebookFile.decode(NotebookFile.encode(Notebook(schemaVersion: 1)))
        XCTAssertEqual(decoded.schemaVersion, Notebook.currentSchemaVersion)
        XCTAssertEqual(Notebook.currentSchemaVersion, 2)
    }

    func testBuildOneNotebookWithSealedPrivateNoteRoundTrips() throws {
        // Shaped like a notebook saved by build 1.0 (1): version 1, morning and private notes, no new fields.
        let key = Sealer.newKeyData()
        let sealed = try Sealer(keyData: key).seal([NotePart(label: "Where did you go wrong today?", text: "Short with the kids.")])
        let id = UUID(), notebookID = UUID()
        let json = """
        {"familyName":"Alex","keyFingerprint":"\(Sealer.fingerprint(of: key))","notebookID":"\(notebookID.uuidString)","schemaVersion":1,
         "notes":[
          {"id":"\(UUID().uuidString)","createdAt":"2026-12-09T13:00:00Z","kind":"morning","audience":"forThem","timeZoneID":"America/New_York",
           "parts":[{"label":"What is ahead of you today, and how do you mean to meet it?","text":"Work."}]},
          {"id":"\(id.uuidString)","createdAt":"2026-12-09T23:00:00Z","kind":"evening","audience":"private","timeZoneID":"America/New_York",
           "parts":[],"sealed":"\(sealed.base64EncodedString())"}]}
        """
        let nb = try NotebookFile.decode(Data(json.utf8))
        XCTAssertEqual(nb.notes.count, 2)
        XCTAssertEqual(nb.notebookID, notebookID)
        let again = try NotebookFile.decode(NotebookFile.encode(nb))
        XCTAssertEqual(again.notes, nb.notes)
        let reopened = try Sealer(keyData: key).open(again.notes[1].sealed!)
        XCTAssertEqual(reopened.first?.text, "Short with the kids.")
    }

    func testOpenAnswerUnderPrivateNoteIsNeverWritten() {
        var secret = note("", date(2026, 3, 1), audience: .private)
        secret.parts = []
        secret.sealed = Data([1])
        var answer = note("READABLE", date(2026, 3, 2))
        answer.replyTo = secret.id
        XCTAssertThrowsError(try NotebookFile.encode(Notebook(notes: [secret, answer]))) { error in
            XCTAssertEqual(error as? NotebookFileError, .unsealedPrivateNote)
        }
    }

    // MARK: One note a day (story 3.2)

    func testTodaysNoteStaysAllDay() {
        let now = date(2026, 12, 11, 20)
        let shownThisMorning = note("morning pick", date(2026, 1, 3), returned: date(2026, 12, 11, 7))
        let other = note("other", date(2026, 2, 3))
        XCTAssertEqual(Returns.today(from: [shownThisMorning, other], now: now, calendar: calendar)?.id, shownThisMorning.id)
        XCTAssertNil(Returns.today(from: [shownThisMorning, other], now: date(2026, 12, 12, 7), calendar: calendar))
    }

    func testTodaysPrivateNoteStaysEvenWhenLocked() {
        let now = date(2026, 12, 11, 20)
        let secret = note("", date(2026, 1, 3), audience: .private, returned: date(2026, 12, 11, 7))
        XCTAssertEqual(Returns.today(from: [secret], now: now, calendar: calendar)?.id, secret.id)
    }

    func testAnswersAreNeverTodaysNote() {
        var answer = note("answer", date(2026, 1, 3), returned: date(2026, 12, 11, 7))
        answer.replyTo = UUID()
        XCTAssertNil(Returns.today(from: [answer], now: date(2026, 12, 11, 20), calendar: calendar))
    }

    func testOnThisDayComesFirst() {
        let now = date(2026, 12, 11)
        let neverShown = note("never shown", date(2026, 6, 1))
        let yearAgo = note("a year ago today", date(2025, 12, 11, 22), returned: date(2026, 3, 1))
        let yesterdays = note("came back yesterday", date(2026, 5, 1), returned: date(2026, 12, 10))
        XCTAssertEqual(Returns.pick(from: [neverShown, yearAgo, yesterdays], now: now, privateUnlocked: false, calendar: calendar)?.id, yearAgo.id)
        // Even when it was the last note to come back (an app left unused for months), its day still brings it back.
        XCTAssertEqual(Returns.pick(from: [neverShown, yearAgo], now: now, privateUnlocked: false, calendar: calendar)?.id, yearAgo.id)
        // Two notes from this date: the one shown most recently waits.
        let twoYearsAgo = note("two years ago today", date(2024, 12, 11), returned: date(2026, 12, 10))
        XCTAssertEqual(Returns.pick(from: [yearAgo, twoYearsAgo], now: now, privateUnlocked: false, calendar: calendar)?.id, yearAgo.id)
        let lockedAnniversary = note("", date(2025, 12, 11), audience: .private)
        XCTAssertEqual(Returns.pick(from: [neverShown, lockedAnniversary], now: now, privateUnlocked: false, calendar: calendar)?.id, neverShown.id)
    }

    func testLeapDayComesBackOnTheTwentyEighth() {
        let leap = note("leap", date(2024, 2, 29))
        XCTAssertTrue(Returns.isAnniversary(leap, now: date(2025, 2, 28), calendar: calendar))
        XCTAssertFalse(Returns.isAnniversary(leap, now: date(2028, 2, 28), calendar: calendar))
        XCTAssertTrue(Returns.isAnniversary(leap, now: date(2028, 2, 29), calendar: calendar))
        XCTAssertFalse(Returns.isAnniversary(note("same year", date(2026, 12, 11, 7)), now: date(2026, 12, 11, 20), calendar: calendar))
    }

    func testAgoInPlainWords() {
        let now = date(2026, 12, 11, 20)
        XCTAssertEqual(Ago.phrase(from: date(2026, 12, 10), to: now, calendar: calendar), "yesterday")
        XCTAssertEqual(Ago.phrase(from: date(2026, 12, 8), to: now, calendar: calendar), "three days ago")
        XCTAssertEqual(Ago.phrase(from: date(2026, 12, 2), to: now, calendar: calendar), "a week ago")
        XCTAssertEqual(Ago.phrase(from: date(2026, 11, 20), to: now, calendar: calendar), "three weeks ago")
        XCTAssertEqual(Ago.phrase(from: date(2025, 11, 20), to: now, calendar: calendar), "a year ago")
        XCTAssertEqual(Ago.phrase(from: date(2025, 12, 11, 7), to: now, calendar: calendar), "a year ago today")
        XCTAssertEqual(Ago.phrase(from: date(2023, 12, 11), to: now, calendar: calendar), "three years ago today")
        XCTAssertEqual(Ago.phrase(from: date(2026, 1, 11), to: now, calendar: calendar), "eleven months ago")
        XCTAssertEqual(Ago.phrase(from: date(2025, 1, 11), to: now, calendar: calendar), "a year ago")
        XCTAssertEqual(Ago.phrase(from: date(2026, 9, 11), to: now, calendar: calendar), "three months ago")
    }

    // MARK: Approved UI upgrades (19 Dec 2026)

    func testKeptHeadStaysFourteenDaysInAShortNotebook() {
        let now = date(2026, 12, 19)
        let notes = [note("recent", date(2026, 11, 1))]
        XCTAssertEqual(Returns.keptHead(for: notes, now: now), Returns.keptHead)
    }

    func testKeptHeadGrowsWithAMultiYearNotebookAndCaps() {
        let now = date(2026, 12, 19)
        let twoYears = [note("old", date(2024, 12, 19))]
        let head = Returns.keptHead(for: twoYears, now: now)
        XCTAssertGreaterThan(head, Returns.keptHead)
        XCTAssertLessThanOrEqual(head, Returns.keptHeadCap)
        let decade = [note("older", date(2016, 1, 1))]
        XCTAssertEqual(Returns.keptHead(for: decade, now: now), Returns.keptHeadCap)
    }

    func testAnniversariesListsEverySameDayNoteNewestFirst() {
        let now = date(2026, 12, 19)
        let yearAgo = note("a year ago", date(2025, 12, 19, 8))
        let twoYears = note("two years", date(2024, 12, 19, 9))
        let otherDay = note("other", date(2025, 12, 18))
        let locked = note("", date(2025, 12, 19), audience: .private)
        let listed = Returns.anniversaries(from: [twoYears, otherDay, yearAgo, locked], now: now, privateUnlocked: false, calendar: calendar)
        XCTAssertEqual(listed.map(\.id), [yearAgo.id, twoYears.id])
        let unlocked = Returns.anniversaries(from: [twoYears, yearAgo, locked], now: now, privateUnlocked: true, calendar: calendar)
        XCTAssertEqual(unlocked.count, 3)
    }

    func testBackdatedNoteExportsToItsOwnYearFile() {
        let written = date(2021, 3, 14, 10)
        let files = FamilyExport.files(for: Notebook(notes: [note("from the journal", written)]), fallbackTimeZone: calendar.timeZone)
        XCTAssertNotNil(files["Notes 2021.txt"])
        XCTAssertNil(files["Notes 2026.txt"])
        XCTAssertTrue(files["Notes 2021.txt"]!.contains("from the journal"))
        XCTAssertTrue(Returns.isAnniversary(note("from the journal", written), now: date(2026, 3, 14), calendar: calendar))
    }

    func testCreationDateNeverGoesPastNow() {
        let now = date(2026, 12, 19, 16)
        XCTAssertEqual(Note.clampedCreationDate(date(2027, 1, 1), now: now), Note.wholeSecond(now))
        let filed = Note.creationDate(on: date(2021, 3, 14), now: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: filed), 2021)
        XCTAssertEqual(calendar.component(.month, from: filed), 3)
        XCTAssertEqual(calendar.component(.day, from: filed), 14)
        XCTAssertLessThanOrEqual(filed, now)
    }

    func testBookletNeverIncludesPrivateNotes() throws {
        let sealed = try Sealer(keyData: Sealer.newKeyData()).seal([NotePart(text: "PRIVATE-MARKER")])
        var leaky = note("PRIVATE-MARKER", date(2026, 5, 1), audience: .private)
        leaky.sealed = sealed
        var original = note("for the family", date(2025, 5, 2))
        original.title = "On staying"
        var answer = note("Better at it now.", date(2026, 9, 1))
        answer.replyTo = original.id
        let booklet = Booklet.document(for: Notebook(notes: [leaky, original, answer], familyName: "Alex"), fallbackTimeZone: calendar.timeZone)
        let dumped = booklet.preface + booklet.years.flatMap { year in
            [year.heading] + year.entries.flatMap { [$0.body, $0.title ?? ""] + $0.answers.map(\.text) }
        }.joined()
        XCTAssertFalse(dumped.contains("PRIVATE-MARKER"))
        XCTAssertTrue(booklet.preface.contains("These are notes written by Alex"))
        XCTAssertEqual(booklet.years.map(\.year), [2025])
        XCTAssertEqual(booklet.years.first?.entries.first?.title, "On staying")
        XCTAssertEqual(booklet.years.first?.entries.first?.answers.first?.text, "Better at it now.")
    }

    // MARK: Phase 2

    func testBackupZipHoldsFamilyFilesAndNeverPrivateText() throws {
        let sealed = try Sealer(keyData: Sealer.newKeyData()).seal([NotePart(text: "PRIVATE-MARKER")])
        var leaky = note("PRIVATE-MARKER", date(2026, 5, 1), audience: .private)
        leaky.sealed = sealed
        let shared = note("for the family", date(2025, 5, 2))
        let notebook = Notebook(notes: [leaky, shared], familyName: "Alex")
        var files: [String: Data] = [:]
        for (name, text) in BackupArchive.textFiles(for: notebook) {
            files[name] = Data(text.utf8)
        }
        files[BackupArchive.bookletFileName] = Data("PDF-BYTES".utf8)
        let zip = BackupArchive.zip(files: files)
        XCTAssertEqual(Array(zip.prefix(2)), [0x50, 0x4b])
        let names = BackupArchive.entryNames(in: zip)
        XCTAssertTrue(names.contains(FamilyExport.readmeFileName))
        XCTAssertTrue(names.contains("Notes 2025.txt"))
        XCTAssertTrue(names.contains(BackupArchive.bookletFileName))
        XCTAssertFalse(names.contains("Notes 2026.txt"))
        let dumped = names.compactMap { BackupArchive.entry($0, in: zip) }.map { String(decoding: $0, as: UTF8.self) }.joined()
        XCTAssertFalse(dumped.contains("PRIVATE-MARKER"))
        XCTAssertTrue(dumped.contains("for the family"))
        XCTAssertEqual(BackupArchive.fileName(on: date(2026, 12, 19), calendar: calendar), "From My Father backup 2026-12-19.zip")
    }

    func testAnnualCheckInShowsAfterJanuaryWhenPriorYearHasNotes() {
        let notes = [note("last year", date(2026, 6, 1))]
        XCTAssertEqual(AnnualCheckIn.yearToReview(now: date(2027, 1, 2), notes: notes, dismissedYear: nil, calendar: calendar), 2026)
        XCTAssertNil(AnnualCheckIn.yearToReview(now: date(2026, 12, 19), notes: notes, dismissedYear: nil, calendar: calendar))
        XCTAssertNil(AnnualCheckIn.yearToReview(now: date(2027, 2, 1), notes: notes, dismissedYear: nil, calendar: calendar))
        XCTAssertNil(AnnualCheckIn.yearToReview(now: date(2027, 1, 2), notes: notes, dismissedYear: 2026, calendar: calendar))
        XCTAssertNil(AnnualCheckIn.yearToReview(now: date(2027, 1, 2), notes: [], dismissedYear: nil, calendar: calendar))
    }

    func testWidgetSnapshotHidesTextWhenLockedAndNeverShowsPrivateNotes() {
        let shared = note("Stay for the last five minutes.", date(2025, 12, 19))
        let secret = note("PRIVATE-MARKER", date(2025, 12, 19), audience: .private)
        let locked = WidgetContent.snapshot(
            returned: shared,
            parts: shared.parts,
            title: nil,
            appLockEnabled: true,
            dateLine: "Friday, December 19, 2025"
        )
        XCTAssertEqual(locked.kind, .locked)
        XCTAssertFalse(locked.body.contains("Stay for the last five minutes."))
        let open = WidgetContent.snapshot(
            returned: shared,
            parts: shared.parts,
            title: nil,
            appLockEnabled: false,
            dateLine: "Friday, December 19, 2025"
        )
        XCTAssertEqual(open.kind, .note)
        XCTAssertTrue(open.body.contains("Stay for the last five minutes."))
        let hidden = WidgetContent.snapshot(
            returned: secret,
            parts: [NotePart(text: "PRIVATE-MARKER")],
            title: nil,
            appLockEnabled: false,
            dateLine: "Friday, December 19, 2025"
        )
        XCTAssertEqual(hidden.kind, .privateReturned)
        XCTAssertFalse(hidden.body.contains("PRIVATE-MARKER"))
        XCTAssertFalse(hidden.heading.contains("PRIVATE-MARKER"))
    }

    func testNoteYearsListsOriginalYearsNewestFirst() {
        let notes = [
            note("a", date(2024, 3, 1)),
            note("b", date(2026, 1, 1)),
            note("c", date(2025, 8, 1))
        ]
        XCTAssertEqual(NoteYears.years(in: notes, calendar: calendar), [2026, 2025, 2024])
        XCTAssertEqual(NoteYears.years(in: [note("only", date(2026, 2, 2))], calendar: calendar), [2026])
    }

    // MARK: Dates (story 5.9)

    func testMovedDayIsFiledAtNoon() {
        let now = date(2026, 12, 21, 22)
        let filed = Note.noonCreationDate(on: date(2015, 6, 3, 23), now: now, calendar: calendar)
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: filed)
        XCTAssertEqual([parts.year, parts.month, parts.day, parts.hour, parts.minute], [2015, 6, 3, 12, 0])
    }

    func testNoonTodayNeverGoesPastNow() {
        let now = date(2026, 12, 21, 9)
        XCTAssertEqual(Note.noonCreationDate(on: now, now: now, calendar: calendar), Note.wholeSecond(now))
    }

    func testDatesBefore1900AreRefused() {
        let old = Date(timeIntervalSince1970: -3_000_000_000)
        XCTAssertEqual(Note.clampedCreationDate(old, now: date(2026, 12, 21)), Note.earliestCreationDate)
        XCTAssertEqual(Calendar(identifier: .gregorian).component(.year, from: Note.earliestCreationDate.addingTimeInterval(86_400)), 1900)
    }

    // MARK: Booklet (story 5.4)

    func testBookletKeepsAVeryLongNoteWhole() {
        let paragraph = String(repeating: "A long line of thinking that runs on. ", count: 40)
        let long = (1...40).map { "Part \($0). " + paragraph }.joined(separator: "\n\n")
        let entry = note(long + " THE-LAST-WORDS", date(2025, 5, 2))
        let booklet = Booklet.document(for: Notebook(notes: [entry], familyName: "Alex"), fallbackTimeZone: calendar.timeZone)
        let body = booklet.years.first?.entries.first?.body ?? ""
        XCTAssertGreaterThan(body.count, 50_000)
        XCTAssertTrue(body.hasSuffix("THE-LAST-WORDS"))
        XCTAssertTrue(body.contains("Part 40."))
    }

    // MARK: Widget (story 5.7)

    func testLockScreenLineNeverHoldsNoteText() {
        let shared = note("THE-NOTE-TEXT", date(2025, 5, 2))
        let snapshot = WidgetContent.snapshot(returned: shared, parts: shared.parts, title: nil, appLockEnabled: false, dateLine: "2 May 2025")
        XCTAssertEqual(snapshot.kind, .note)
        XCTAssertFalse(snapshot.lockScreenLine.contains("THE-NOTE-TEXT"))
        XCTAssertFalse(snapshot.lockScreenLine.contains("2025"))
        XCTAssertEqual(snapshot.lockScreenLine, "A note came back.")
    }

    func testPrivateReturnedNoteShowsNoDate() {
        let secret = note("", date(2025, 5, 2), audience: .private)
        let snapshot = WidgetContent.snapshot(returned: secret, parts: nil, title: nil, appLockEnabled: false, dateLine: "2 May 2025")
        XCTAssertEqual(snapshot.kind, .privateReturned)
        XCTAssertEqual(snapshot.dateLine, "")
    }
}
