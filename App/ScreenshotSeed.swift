import Foundation
import NotebookCore

/// Deterministic demo notes for simulator screenshots. Launch with `-ScreenshotDemo`.
/// Fictional text only. Never Graham's notes. Debug builds only: in a TestFlight or App Store build every flag is
/// false, whatever the launch arguments say.
enum ScreenshotSeed {
    private static func flag(_ name: String) -> Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(name)
        #else
        return false
        #endif
    }

    static var isEnabled: Bool {
        flag("-ScreenshotDemo")
    }

    static var openWrite: Bool {
        flag("-ScreenshotWrite")
    }

    static var openDetail: Bool {
        flag("-ScreenshotDetail")
    }

    static var openSettings: Bool {
        flag("-ScreenshotSettings")
    }

    static var scrollFamily: Bool {
        flag("-ScreenshotFamilyScroll")
    }

    static func apply(to notebook: inout Notebook, now: Date = Date(), calendar: Calendar = .current) {
        if notebook.notebookID == nil { notebook.notebookID = UUID() }
        if notebook.familyName == nil { notebook.familyName = "Alex" }
        guard notebook.notes.isEmpty else { return }
        notebook.notes = notes(now: now, calendar: calendar)
    }

    static func notes(now: Date = Date(), calendar: Calendar = .current) -> [Note] {
        func day(_ yearsAgo: Int, month: Int, day: Int, hour: Int = 8) -> Date {
            var parts = calendar.dateComponents([.year, .month, .day], from: now)
            parts.year = (parts.year ?? 2026) - yearsAgo
            parts.month = month
            parts.day = day
            parts.hour = hour
            parts.minute = 12
            return calendar.date(from: parts) ?? now
        }

        let anniversary = Note(
            createdAt: day(1, month: calendar.component(.month, from: now), day: calendar.component(.day, from: now), hour: 9),
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "The mornings you don't rush are the ones you remember ten years later.")],
            timeZoneID: TimeZone.current.identifier,
            kept: true
        )
        let olderAnniversary = Note(
            createdAt: day(2, month: calendar.component(.month, from: now), day: calendar.component(.day, from: now), hour: 7),
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "Stay for the last five minutes. That is when the day tells you what it was.")],
            timeZoneID: TimeZone.current.identifier
        )
        var answer1 = Note(
            createdAt: calendar.date(byAdding: .month, value: -6, to: now) ?? now,
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "I read this again on a quiet Sunday, and it still holds.")],
            replyTo: anniversary.id,
            timeZoneID: TimeZone.current.identifier
        )
        var answer2 = Note(
            createdAt: calendar.date(byAdding: .month, value: -2, to: now) ?? now,
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "The slow mornings turned out to be the ones I kept.")],
            replyTo: anniversary.id,
            timeZoneID: TimeZone.current.identifier
        )
        answer1.replyTo = anniversary.id
        answer2.replyTo = anniversary.id

        let todayNote = Note(
            createdAt: calendar.date(byAdding: .hour, value: -3, to: now) ?? now,
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "Fix the small things while they are still small.")],
            timeZoneID: TimeZone.current.identifier
        )
        let kept = Note(
            createdAt: calendar.date(byAdding: .day, value: -9, to: now) ?? now,
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "We took the long way home, past the river, with the windows down and no particular place to be.")],
            timeZoneID: TimeZone.current.identifier,
            kept: true
        )
        let earlier = Note(
            createdAt: calendar.date(byAdding: .day, value: -27, to: now) ?? now,
            kind: .free,
            audience: .forThem,
            parts: [NotePart(text: "A good day is one you were present for.")],
            timeZoneID: TimeZone.current.identifier
        )
        return [anniversary, olderAnniversary, answer1, answer2, todayNote, kept, earlier]
    }
}
