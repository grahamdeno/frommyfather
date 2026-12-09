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
            .filter { $0.audience == .forThem && !Note.isBlank($0.parts) }
            .sorted { $0.createdAt < $1.createdAt }

        var byYear: [Int: [Note]] = [:]
        for note in shared {
            let cal = calendar(for: note, fallback: fallbackTimeZone)
            byYear[cal.component(.year, from: note.createdAt), default: []].append(note)
        }

        var result: [String: String] = [readmeFileName: readme(familyName: notebook.familyName)]
        for (year, notes) in byYear {
            let header = heading(year: year, familyName: notebook.familyName)
            let body = notes.map {
                entry(for: $0, calendar: calendar(for: $0, fallback: fallbackTimeZone), locale: locale)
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

    static func entry(for note: Note, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateFormat = "EEEE, MMMM d, yyyy, h:mm a"

        var lines = [formatter.string(from: note.createdAt)]
        switch note.kind {
        case .morning: lines.append("Morning")
        case .evening: lines.append("Evening")
        case .free: break
        }
        lines.append("")
        for part in note.parts {
            let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            if let label = part.label {
                lines.append(label)
            }
            lines.append(text)
            lines.append("")
        }
        while lines.last == "" { lines.removeLast() }
        return lines.joined(separator: "\n") + "\n\n* * *"
    }

    public static func readme(familyName: String?) -> String {
        let who: String
        if let name = familyName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            who = name
        } else {
            who = "the person who kept them"
        }
        return """
        These are notes written by \(who) in an app called From My Father.

        They were written to themselves, not to you, so they are honest rather than polished. They were kept here \
        so that you could read them one day.

        Each file holds one year, oldest note first. They are plain text and open in any app that reads text.

        Notes marked private are not in these files. They stayed locked on the phone.

        """
    }
}
