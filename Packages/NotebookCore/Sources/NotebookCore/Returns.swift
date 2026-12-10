import Foundation

/// Chooses the past note that comes back when the app opens.
///
/// Rules (1.0):
/// 1. Only notes written before the start of today can come back. Answers never come back on their own; they show
///    under the note they answer.
/// 2. Private notes come back only while private notes are unlocked.
/// 3. A note that has never come back goes first; after that, the one that came back longest ago.
/// 4. A note marked Keep counts as having come back `keptHead` earlier than it did, so it returns more often.
/// 5. The note that came back most recently never comes back again next, unless it is the only one.
/// 6. Ties go to the older note.
public enum Returns {
    public static let keptHead: TimeInterval = 14 * 24 * 60 * 60

    public static func pick(
        from notes: [Note],
        now: Date,
        privateUnlocked: Bool,
        calendar: Calendar = .current
    ) -> Note? {
        let startOfToday = calendar.startOfDay(for: now)
        var candidates = notes.filter { note in
            !note.isAnswer && note.createdAt < startOfToday && (note.audience == .forThem || privateUnlocked)
        }
        let lastShown = notes.filter { $0.lastReturnedAt != nil }.max { $0.lastReturnedAt! < $1.lastReturnedAt! }
        if candidates.count > 1, let lastShown {
            candidates.removeAll { $0.id == lastShown.id }
        }
        func effective(_ note: Note) -> Date? {
            guard let last = note.lastReturnedAt else { return nil }
            return note.isKept ? last.addingTimeInterval(-keptHead) : last
        }
        return candidates.min { a, b in
            switch (effective(a), effective(b)) {
            case (nil, .some): return true
            case (.some, nil): return false
            case let (.some(x), .some(y)) where x != y: return x < y
            default: return a.createdAt < b.createdAt
            }
        }
    }
}
