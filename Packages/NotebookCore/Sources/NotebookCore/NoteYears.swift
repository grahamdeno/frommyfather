import Foundation

/// Years that hold at least one original note, newest first. Used for the Notes year-jump bar.
public enum NoteYears {
    public static func years(in notes: [Note], calendar: Calendar = .current) -> [Int] {
        let years = Set(notes.filter { !$0.isAnswer }.map { calendar.component(.year, from: $0.createdAt) })
        return years.sorted(by: >)
    }
}
