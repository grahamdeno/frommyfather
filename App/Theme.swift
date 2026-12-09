import SwiftUI

/// Design tokens. Source of truth: docs/design-system/README.md.
/// Paper and ink: warm light ground, dark brown ink, one oxblood accent. System serif (New York) for writing and
/// reading, system sans for labels. All text uses Dynamic Type styles so it grows with the person's text size.
enum Theme {
    static let ground = Color("Ground")
    static let ink = Color("Ink")
    static let muted = Color("Muted")
    static let accent = Color("AccentColor")
    static let rule = Color("Rule")

    static let reading = Font.system(.title3, design: .serif)
    static let writing = Font.system(.body, design: .serif)
    static let heading = Font.system(.largeTitle, design: .serif)
    static let label = Font.system(.subheadline)
    static let action = Font.system(.headline)

    static let pad: CGFloat = 20
    static let minTarget: CGFloat = 44
}

/// A word button: actions are words, never icon-only, at least 44 points tall.
struct WordButton: View {
    let title: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.action)
                .foregroundStyle(prominent ? Theme.ground : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
                .padding(.vertical, 6)
                .background(prominent ? Theme.accent : Theme.ground)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.rule, lineWidth: prominent ? 0 : 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

enum Dates {
    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    static func relative(_ date: Date, now: Date = Date()) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date), to: Calendar.current.startOfDay(for: now)).day ?? 0
        switch days {
        case 1: return "yesterday"
        case 2..<14: return "\(days) days ago"
        case 14..<60: return "\(days / 7) weeks ago"
        case 60..<730: return "\(days / 30) months ago"
        default: return "\(days / 365) years ago"
        }
    }

    static func whenCopied(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }
}
