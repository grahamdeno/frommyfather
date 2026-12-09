import Foundation

/// The fixed prompts for each layout. The evening review follows the three questions Epictetus quotes in
/// Discourses 3.10, and always ends with a line for tomorrow.
public enum Prompts {
    public static let morning = ["What is ahead of you today, and how do you mean to meet it?"]

    public static let evening = [
        "Where did you go wrong today?",
        "What did you do well?",
        "What did you leave undone?",
        "Tomorrow:"
    ]

    public static func labels(for kind: NoteKind) -> [String?] {
        switch kind {
        case .free: return [nil]
        case .morning: return morning
        case .evening: return evening
        }
    }

    /// Empty parts, one per prompt, ready for writing.
    public static func blankParts(for kind: NoteKind) -> [NotePart] {
        labels(for: kind).map { NotePart(label: $0, text: "") }
    }
}
