import Foundation

/// Chooses the past note that comes back.
///
/// Rules (1.0, as revised 11 Dec 2026):
/// 1. One note a day. It is chosen the first time Today is on screen that day, and stays for the rest of the day:
///    reopening the app or unlocking private notes does not change it (`today`).
/// 2. Only notes written before the start of today can come back. Answers never come back on their own; they show
///    under the note they answer.
/// 3. Private notes are chosen only while private notes are unlocked.
/// 4. A note written on today's date in an earlier year comes first, even if it was the last to come back. Notes from
///    29 February count as 28 February in other years.
/// 5. Otherwise, a note that has never come back goes first; after that, the one that came back longest ago.
/// 6. A note marked Keep counts as having come back `keptHead` earlier than it did, so it returns more often.
/// 7. Within the notes left by rule 4, the one that came back most recently is skipped, unless it is the only one.
/// 8. Ties go to the older note.
public enum Returns {
    public static let keptHead: TimeInterval = 14 * 24 * 60 * 60

    /// The note already chosen today, if any: the one whose `lastReturnedAt` falls today. Returned whether or not
    /// private notes are locked; the screen decides whether its text can show.
    public static func today(from notes: [Note], now: Date, calendar: Calendar = .current) -> Note? {
        notes
            .filter { !$0.isAnswer && $0.lastReturnedAt.map { calendar.isDate($0, inSameDayAs: now) } == true }
            .max { $0.lastReturnedAt! < $1.lastReturnedAt! }
    }

    /// True when `note` was written on this day of the year in an earlier year.
    public static func isAnniversary(_ note: Note, now: Date, calendar: Calendar = .current) -> Bool {
        let written = calendar.dateComponents([.year, .month, .day], from: note.createdAt)
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        guard let wy = written.year, let ty = today.year, wy < ty else { return false }
        if written.month == today.month && written.day == today.day { return true }
        // 29 February comes back on 28 February in years without one.
        if written.month == 2, written.day == 29, today.month == 2, today.day == 28 {
            let leap = calendar.range(of: .day, in: .month, for: now)?.count == 29
            return !leap
        }
        return false
    }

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
        // Notes from this date in an earlier year come first; within whichever set is left, the note shown most
        // recently is skipped unless it is the only one.
        let anniversaries = candidates.filter { isAnniversary($0, now: now, calendar: calendar) }
        if !anniversaries.isEmpty { candidates = anniversaries }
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

/// How long ago a note was written, in plain words: "yesterday", "three weeks ago", "a year ago today".
public enum Ago {
    public static func phrase(from date: Date, to now: Date, calendar: Calendar = .current) -> String {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: now)
        let parts = calendar.dateComponents([.year, .month, .day], from: start, to: end)
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        let years = parts.year ?? 0
        let months = (parts.month ?? 0) + years * 12
        if years >= 1 {
            let base = years == 1 ? "a year ago" : "\(word(years)) years ago"
            let sameDay = (parts.month ?? 0) == 0 && (parts.day ?? 0) == 0
            return sameDay ? base + " today" : base
        }
        if months >= 1 { return months == 1 ? "a month ago" : "\(word(months)) months ago" }
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        case 2..<7: return "\(word(days)) days ago"
        case 7..<14: return "a week ago"
        default: return "\(word(days / 7)) weeks ago"
        }
    }

    static func word(_ n: Int) -> String {
        let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        return n < words.count ? words[n] : String(n)
    }
}
