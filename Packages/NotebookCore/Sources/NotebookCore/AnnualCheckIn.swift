import Foundation

/// A quiet once-a-year check-in: after 1 January, when notes exist from the year that just ended.
public enum AnnualCheckIn {
    /// The year the banner should name, or nil when it should stay hidden.
    public static func yearToReview(
        now: Date,
        notes: [Note],
        dismissedYear: Int?,
        calendar: Calendar = .current
    ) -> Int? {
        let year = calendar.component(.year, from: now)
        let prior = year - 1
        // The check-in belongs to January, after the year has turned.
        guard calendar.component(.month, from: now) == 1 else { return nil }
        guard dismissedYear != prior else { return nil }
        let hasPriorYear = notes.contains { note in
            !note.isAnswer && calendar.component(.year, from: note.createdAt) == prior
        }
        return hasPriorYear ? prior : nil
    }
}
