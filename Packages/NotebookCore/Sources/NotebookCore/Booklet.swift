import Foundation

/// The For them notes as a booklet: a preface, then each year, oldest note first, with indented answers.
/// Private notes never appear. Used for the printed or saved PDF; the family folder stays plain text.
public enum Booklet {
    public struct Answer: Equatable, Sendable {
        public var dateLine: String
        public var text: String
        public init(dateLine: String, text: String) {
            self.dateLine = dateLine
            self.text = text
        }
    }

    public struct Entry: Equatable, Sendable {
        public var dateLine: String
        public var title: String?
        public var body: String
        public var answers: [Answer]
        public init(dateLine: String, title: String?, body: String, answers: [Answer]) {
            self.dateLine = dateLine
            self.title = title
            self.body = body
            self.answers = answers
        }
    }

    public struct Year: Equatable, Sendable {
        public var year: Int
        public var heading: String
        public var entries: [Entry]
        public init(year: Int, heading: String, entries: [Entry]) {
            self.year = year
            self.heading = heading
            self.entries = entries
        }
    }

    public struct Document: Equatable, Sendable {
        public var preface: String
        public var years: [Year]
        public init(preface: String, years: [Year]) {
            self.preface = preface
            self.years = years
        }
    }

    public static func document(
        for notebook: Notebook,
        fallbackTimeZone: TimeZone = .current,
        locale: Locale = Locale(identifier: "en_US")
    ) -> Document {
        let shared = notebook.notes
            .filter { $0.audience == .forThem && !$0.isAnswer && !Note.isBlank($0.parts) }
            .sorted { $0.createdAt < $1.createdAt }
        var answers: [UUID: [Note]] = [:]
        for answer in notebook.notes where answer.isAnswer && answer.audience == .forThem && !Note.isBlank(answer.parts) {
            answers[answer.replyTo!, default: []].append(answer)
        }

        var byYear: [Int: [Note]] = [:]
        for note in shared {
            let cal = FamilyExport.calendar(for: note, fallback: fallbackTimeZone)
            byYear[cal.component(.year, from: note.createdAt), default: []].append(note)
        }

        let years = byYear.keys.sorted().map { year -> Year in
            let notes = byYear[year] ?? []
            let entries = notes.map { note -> Entry in
                let cal = FamilyExport.calendar(for: note, fallback: fallbackTimeZone)
                let replies = (answers[note.id] ?? []).sorted { $0.createdAt < $1.createdAt }.map { answer in
                    let answerCal = FamilyExport.calendar(for: answer, fallback: fallbackTimeZone)
                    return Answer(
                        dateLine: FamilyExport.dateLine(answer.createdAt, calendar: answerCal, locale: locale),
                        text: FamilyExport.textLines(answer.parts).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                }
                let body = FamilyExport.textLines(note.parts).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                return Entry(
                    dateLine: FamilyExport.dateLine(note.createdAt, calendar: cal, locale: locale),
                    title: Note.cleanTitle(note.title),
                    body: body,
                    answers: replies
                )
            }
            return Year(year: year, heading: FamilyExport.heading(year: year, familyName: notebook.familyName), entries: entries)
        }

        return Document(preface: FamilyExport.readme(familyName: notebook.familyName), years: years)
    }
}
