import Foundation

/// What the Home Screen and Lock Screen widget may show. Private note text never appears here.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case locked
        case note
        case privateReturned
        case empty
    }

    public var kind: Kind
    public var heading: String
    public var body: String
    public var dateLine: String

    public init(kind: Kind, heading: String, body: String, dateLine: String) {
        self.kind = kind
        self.heading = heading
        self.body = body
        self.dateLine = dateLine
    }

    /// The only line the Lock Screen shows: never note text or a date.
    public var lockScreenLine: String {
        switch kind {
        case .locked: return WidgetContent.lockedHeading
        case .note, .privateReturned: return WidgetContent.lockScreenNote
        case .empty: return WidgetContent.emptyHeading
        }
    }
}

public enum WidgetContent {
    public static let lockedHeading = "From My Father is locked."
    public static let lockedBody = "Open the app to read today's note."
    public static let emptyHeading = "From My Father"
    public static let emptyBody = "What you write today starts coming back tomorrow."
    public static let privateHeading = "A private note came back."
    public static let privateBody = "Open From My Father to read it."
    public static let noteHeading = "From you"
    public static let lockScreenNote = "A note came back."

    /// Builds the widget's snapshot. When the app lock is on, note text is left out.
    /// Only a For them note's readable text is included, and only while the lock is off.
    public static func snapshot(
        returned: Note?,
        parts: [NotePart]?,
        title: String?,
        appLockEnabled: Bool,
        dateLine: String
    ) -> WidgetSnapshot {
        if appLockEnabled {
            return WidgetSnapshot(kind: .locked, heading: lockedHeading, body: lockedBody, dateLine: "")
        }
        guard let returned else {
            return WidgetSnapshot(kind: .empty, heading: emptyHeading, body: emptyBody, dateLine: "")
        }
        if returned.audience == .private {
            // A private note's date says when something private was written: it stays out too.
            return WidgetSnapshot(kind: .privateReturned, heading: privateHeading, body: privateBody, dateLine: "")
        }
        let text = readableText(title: title, parts: parts ?? returned.parts)
        return WidgetSnapshot(kind: .note, heading: noteHeading, body: text, dateLine: dateLine)
    }

    static func readableText(title: String?, parts: [NotePart]) -> String {
        var lines: [String] = []
        if let title = Note.cleanTitle(title) { lines.append(title) }
        for part in parts {
            let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { lines.append(text) }
        }
        let joined = lines.joined(separator: "\n")
        if joined.count <= 280 { return joined }
        let end = joined.index(joined.startIndex, offsetBy: 280)
        return String(joined[..<end]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
