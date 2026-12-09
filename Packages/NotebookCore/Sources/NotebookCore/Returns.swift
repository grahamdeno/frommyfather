import Foundation

/// Chooses the past note that comes back when the app opens.
///
/// Rules (1.0):
/// 1. Only notes written before the start of today can come back.
/// 2. Private notes come back only while private notes are unlocked.
/// 3. A note that has never come back goes first; after that, the one that came back longest ago.
/// 4. Ties go to the older note.
public enum Returns {
    public static func pick(
        from notes: [Note],
        now: Date,
        privateUnlocked: Bool,
        calendar: Calendar = .current
    ) -> Note? {
        let startOfToday = calendar.startOfDay(for: now)
        let candidates = notes.filter { note in
            note.createdAt < startOfToday && (note.audience == .forThem || privateUnlocked)
        }
        return candidates.min { a, b in
            switch (a.lastReturnedAt, b.lastReturnedAt) {
            case (nil, .some): return true
            case (.some, nil): return false
            case let (.some(x), .some(y)) where x != y: return x < y
            default: return a.createdAt < b.createdAt
            }
        }
    }
}
