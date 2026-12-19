import Foundation

/// An unsaved draft the person discarded. Held in memory so Undo can bring the writing back.
/// Private text is kept only in sealed form when a key exists; otherwise it stays in memory, never on disk in the clear.
public struct DiscardedDraft: Equatable, Sendable {
    public var key: String
    public var audience: Audience
    public var text: String?
    public var title: String?
    public var sealed: Data?
    public var createdAt: Date?

    public init(
        key: String,
        audience: Audience,
        text: String? = nil,
        title: String? = nil,
        sealed: Data? = nil,
        createdAt: Date? = nil
    ) {
        self.key = key
        self.audience = audience
        self.text = text
        self.title = title
        self.sealed = sealed
        self.createdAt = createdAt
    }

    public var isPrivate: Bool { audience == .private || sealed != nil }
}
