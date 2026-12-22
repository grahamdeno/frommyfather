import Foundation

/// Who a note is for. `forThem` notes are exported for the family; `private` notes never leave the app,
/// and their text is stored encrypted with a key kept in the synced iCloud Keychain.
public enum Audience: String, Codable, Sendable, CaseIterable {
    case forThem
    case `private`
}

/// The layout a note was written in.
public enum NoteKind: String, Codable, Sendable, CaseIterable {
    case free
    case morning
    case evening
}

/// One labelled piece of a note. A free note has one part with no label; a morning or evening note has one part
/// per prompt, in order.
public struct NotePart: Codable, Equatable, Sendable {
    /// The label a private note's title carries inside its sealed parts.
    public static let titleLabel = "\u{0}title"

    public var label: String?
    public var text: String

    public init(label: String? = nil, text: String) {
        self.label = label
        self.text = text
    }
}

/// A note as the app stores it. For a `private` note, `parts` is empty and `sealed` holds the encrypted parts.
///
/// `bookID` is unused in 1.0; it exists so Books (1.1) need no data migration. `replyTo` marks an answer.
public struct Note: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var editedAt: Date?
    public var kind: NoteKind
    public var audience: Audience
    public var parts: [NotePart]
    public var sealed: Data?
    public var bookID: UUID?
    public var replyTo: UUID?
    public var lastReturnedAt: Date?
    /// The time zone the note was written in, so the family copy shows the writer's own date and time.
    public var timeZoneID: String?
    /// A title, offered once a note runs long. Nil for most notes. For a private note it is sealed with the text
    /// (kept as a part labelled `NotePart.titleLabel`), so this stays nil.
    public var title: String?
    /// Marked Keep: comes back more often.
    public var kept: Bool?

    public init(
        id: UUID = UUID(),
        createdAt: Date,
        editedAt: Date? = nil,
        kind: NoteKind,
        audience: Audience,
        parts: [NotePart],
        sealed: Data? = nil,
        bookID: UUID? = nil,
        replyTo: UUID? = nil,
        lastReturnedAt: Date? = nil,
        timeZoneID: String? = nil,
        title: String? = nil,
        kept: Bool? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.editedAt = editedAt
        self.kind = kind
        self.audience = audience
        self.parts = parts
        self.sealed = sealed
        self.bookID = bookID
        self.replyTo = replyTo
        self.lastReturnedAt = lastReturnedAt
        self.timeZoneID = timeZoneID
        self.title = title
        self.kept = kept
    }

    /// A title as stored: trimmed, and nil when empty.
    public static func cleanTitle(_ title: String?) -> String? {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// An answer to an earlier note.
    public var isAnswer: Bool { replyTo != nil }
    public var isKept: Bool { kept == true }

    /// A note long enough to be offered a title: three or more paragraphs, or 600 or more characters.
    public static func looksLong(_ text: String) -> Bool {
        let paragraphs = text.split(whereSeparator: \.isNewline)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return paragraphs.count >= 3 || text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 600
    }

    /// Dates are kept to the whole second, so what is in memory matches what is on disk.
    public static func wholeSecond(_ date: Date) -> Date {
        Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
    }

    /// The earliest date a note can be filed under: 1 January 1900, 00:00 UTC. Earlier years would make yearly file
    /// names the family copy doesn't recognise.
    public static let earliestCreationDate = Date(timeIntervalSince1970: -2_208_988_800)

    /// A creation date the writer chose: never later than `now`, never before 1900, kept to the whole second.
    public static func clampedCreationDate(_ date: Date, now: Date = Date()) -> Date {
        wholeSecond(max(earliestCreationDate, min(date, now)))
    }

    /// The date for a note moved to, or scanned under, another day: 12:00 on that day, never later than `now` and
    /// never before 1900. A fixed noon, so a page written years ago is not stamped with tonight's clock time.
    public static func noonCreationDate(on day: Date, now: Date = Date(), calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        parts.hour = 12
        parts.minute = 0
        parts.second = 0
        let noon = calendar.date(from: parts) ?? day
        return clampedCreationDate(noon, now: now)
    }

    /// The day `day` at the clock time of `now`, never later than `now`. Used when a scanned journal entry is
    /// filed under the date it was written.
    public static func creationDate(on day: Date, now: Date = Date(), calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        let time = calendar.dateComponents([.hour, .minute, .second], from: now)
        parts.hour = time.hour
        parts.minute = time.minute
        parts.second = time.second
        let combined = calendar.date(from: parts) ?? day
        return clampedCreationDate(combined, now: now)
    }

    /// True when no part has any visible text.
    public static func isBlank(_ parts: [NotePart]) -> Bool {
        parts.allSatisfy { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

/// The whole notebook as stored on disk. `schemaVersion` lets later versions read older files.
///
/// `notebookID` ties the family folder to this notebook, so a fresh install never overwrites or removes the files an
/// earlier notebook left there. `keyFingerprint` records which Keychain key sealed the private notes, so a new key
/// is never made while sealed notes exist.
public struct Notebook: Codable, Equatable, Sendable {
    /// 2 (9 Dec 2026): notes gained optional `title` and `kept`, and answers (`replyTo`). Version 1 files still read.
    public static let currentSchemaVersion = 2

    public var schemaVersion: Int
    public var notebookID: UUID?
    public var notes: [Note]
    public var familyName: String?
    public var keyFingerprint: String?
    /// A subfolder of the family folder, used when the top folder belongs to an earlier notebook and the person
    /// chose to keep both. Nil means the top of the From My Father folder.
    public var familyFolderName: String?

    public init(
        schemaVersion: Int = Notebook.currentSchemaVersion,
        notebookID: UUID? = nil,
        notes: [Note] = [],
        familyName: String? = nil,
        keyFingerprint: String? = nil,
        familyFolderName: String? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.notebookID = notebookID
        self.notes = notes
        self.familyName = familyName
        self.keyFingerprint = keyFingerprint
        self.familyFolderName = familyFolderName
    }

    public var hasSealedNotes: Bool { notes.contains { $0.audience == .private } }

    /// The audience an answer to `parentID` must have, or nil when the writer may choose. Answers to a private note
    /// are always private.
    public func forcedAudience(forAnswerTo parentID: UUID?) -> Audience? {
        guard let parentID, notes.first(where: { $0.id == parentID })?.audience == .private else { return nil }
        return .private
    }

    /// The For them answers to a note, which must be sealed when the note becomes private.
    public func openAnswers(to parentID: UUID) -> [Note] {
        notes.filter { $0.replyTo == parentID && $0.audience == .forThem }
    }

    /// The notebook without a note and its answers.
    public func removing(_ id: UUID) -> Notebook {
        var copy = self
        copy.notes.removeAll { $0.id == id || $0.replyTo == id }
        return copy
    }
}
