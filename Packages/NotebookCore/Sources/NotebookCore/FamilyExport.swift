import Foundation

/// Builds the plain-text files written to the family folder.
///
/// The promise this type keeps: a private note never appears in any exported file. It reads only `parts`, and a
/// private note's `parts` are empty; it also filters private notes out explicitly, and a test proves both.
public enum FamilyExport {
    public static let readmeFileName = "Read this first.txt"

    /// The calendar for a note: Gregorian always (file names stay "Notes 2026.txt"), in the zone the note was written
    /// in, or the fallback zone for notes without one.
    static func calendar(for note: Note, fallback: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = note.timeZoneID.flatMap(TimeZone.init(identifier:)) ?? fallback
        return cal
    }

    /// One file per calendar year: "Notes 2026.txt" -> contents.
    public static func files(
        for notebook: Notebook,
        fallbackTimeZone: TimeZone = .current,
        locale: Locale = Locale(identifier: "en_US")
    ) -> [String: String] {
        let shared = notebook.notes
            .filter { $0.audience == .forThem && !$0.isAnswer && !Note.isBlank($0.parts) }
            .sorted { $0.createdAt < $1.createdAt }
        // Answers appear under the note they answer, only when both are For them.
        var answers: [UUID: [Note]] = [:]
        for answer in notebook.notes where answer.isAnswer && answer.audience == .forThem && !Note.isBlank(answer.parts) {
            answers[answer.replyTo!, default: []].append(answer)
        }

        var byYear: [Int: [Note]] = [:]
        for note in shared {
            let cal = calendar(for: note, fallback: fallbackTimeZone)
            byYear[cal.component(.year, from: note.createdAt), default: []].append(note)
        }

        var result: [String: String] = [readmeFileName: readme(familyName: notebook.familyName)]
        for (year, notes) in byYear {
            let header = heading(year: year, familyName: notebook.familyName)
            let body = notes.map { note in
                let replies = (answers[note.id] ?? []).sorted { $0.createdAt < $1.createdAt }
                return entry(for: note, answers: replies, fallbackTimeZone: fallbackTimeZone, locale: locale)
            }.joined(separator: "\n\n")
            result["Notes \(year).txt"] = header + "\n\n" + body + "\n"
        }
        return result
    }

    static func heading(year: Int, familyName: String?) -> String {
        if let name = familyName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return "\(name), notes kept in \(year)"
        }
        return "Notes kept in \(year)"
    }

    static func dateLine(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateFormat = "EEEE, MMMM d, yyyy, h:mm a"
        return formatter.string(from: date)
    }

    static func entry(for note: Note, answers: [Note] = [], fallbackTimeZone: TimeZone, locale: Locale) -> String {
        let cal = calendar(for: note, fallback: fallbackTimeZone)
        var lines = [dateLine(note.createdAt, calendar: cal, locale: locale)]
        switch note.kind {
        case .morning: lines.append("Morning")
        case .evening: lines.append("Evening")
        case .free: break
        }
        if let title = note.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            lines.append(title)
        }
        lines.append("")
        lines.append(contentsOf: textLines(note.parts))
        for answer in answers {
            let answerCal = calendar(for: answer, fallback: fallbackTimeZone)
            lines.append("    Answered \(dateLine(answer.createdAt, calendar: answerCal, locale: locale)):")
            for line in textLines(answer.parts) {
                lines.append(line.isEmpty ? "" : "    " + line)
            }
        }
        while lines.last == "" { lines.removeLast() }
        return lines.joined(separator: "\n") + "\n\n* * *"
    }

    static func textLines(_ parts: [NotePart]) -> [String] {
        var lines: [String] = []
        for part in parts {
            let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            if let label = part.label {
                lines.append(label)
            }
            lines.append(contentsOf: text.components(separatedBy: "\n"))
            lines.append("")
        }
        return lines
    }

    public static func readme(familyName: String?) -> String {
        let name = familyName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let who = name.isEmpty ? "the writer" : name
        let subject = name.isEmpty ? "The writer" : name
        let owner = name.isEmpty ? "the writer's" : "\(name)'s"
        return """
        These are notes written by \(who) in an app called From My Father.

        \(subject) wrote them to think things through, not to be read. That is why they are honest rather than \
        polished. They were kept here so that you could read them one day.

        Each file holds one year, oldest note first. Where a note has indented lines beginning "Answered", \
        \(who) came back to it later and wrote again.

        Please copy this folder somewhere of your own. If you reached it through an Apple Legacy Contact account, \
        that account closes three years after it was opened, and these files go with it. They are plain text and \
        will open on any computer.

        Some notes were kept private and are not here. That was \(owner) choice.

        """
    }
}
