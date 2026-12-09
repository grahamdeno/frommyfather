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
    public var label: String?
    public var text: String

    public init(label: String? = nil, text: String) {
        self.label = label
        self.text = text
    }
}

/// A note as the app stores it. For a `private` note, `parts` is empty and `sealed` holds the encrypted parts.
///
/// `bookID` and `replyTo` are unused in 1.0. They exist so Books and dated replies (1.1) need no data migration.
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
        lastReturnedAt: Date? = nil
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
    }

    /// True when no part has any visible text.
    public static func isBlank(_ parts: [NotePart]) -> Bool {
        parts.allSatisfy { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

/// The whole notebook as stored on disk. `schemaVersion` lets later versions read older files.
public struct Notebook: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var notes: [Note]
    public var familyName: String?

    public init(schemaVersion: Int = Notebook.currentSchemaVersion, notes: [Note] = [], familyName: String? = nil) {
        self.schemaVersion = schemaVersion
        self.notes = notes
        self.familyName = familyName
    }
}
