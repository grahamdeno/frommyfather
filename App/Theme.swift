import SwiftUI

/// Design tokens. Source of truth: docs/design-system/README.md.
/// Paper and ink: warm light ground, deep indigo ink, one ink-blue accent. System serif (New York) for writing and
/// reading, system sans for labels. All text uses Dynamic Type styles so it grows with the person's text size.
enum Theme {
    static let ground = Color("Ground")
    static let ink = Color("Ink")
    static let muted = Color("Muted")
    static let accent = Color("AccentColor")
    static let rule = Color("Rule")

    static let reading = Font.system(.title3, design: .serif)
    static let returned = Font.system(.title2, design: .serif)
    static let title = Font.system(.title2, design: .serif).weight(.medium)
    static let writing = Font.system(.body, design: .serif)
    static let heading = Font.system(.largeTitle, design: .serif)
    static let label = Font.system(.subheadline)
    static let action = Font.system(.headline)

    static let pad: CGFloat = 20
    static let minTarget: CGFloat = 44
}

/// A word button: actions are plain words, never icon-only or boxed, at least 44 points tall.
/// Prominent words use the accent; others use the ink color.
struct WordButton: View {
    let title: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.action)
                .foregroundStyle(prominent ? Theme.accent : Theme.ink)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A row of word actions that wraps into a column when the text is too large to fit on one line.
struct ActionRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) { content }
            VStack(alignment: .leading, spacing: 0) { content }
        }
    }
}

/// A thin rule between sections.
struct Rule: View {
    var body: some View {
        Theme.rule.frame(height: 1).accessibilityHidden(true)
    }
}

/// Small uppercase label used above a section ("Came back today").
struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(.footnote).weight(.medium))
            .tracking(0.8)
            .foregroundStyle(Theme.muted)
            .accessibilityAddTraits(.isHeader)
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
