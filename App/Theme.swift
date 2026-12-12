import NotebookCore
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
    /// Short notes read large; long ones read at body size so lines stay a comfortable length.
    static let returned = Font.system(.title2, design: .serif)
    static let placeholder = Font.system(.title3, design: .serif)
    static let sectionHeading = Font.system(.title2, design: .serif).weight(.medium)
    static let title = Font.system(.title2, design: .serif).weight(.medium)
    static let writing = Font.system(.body, design: .serif)
    static let heading = Font.system(.largeTitle, design: .serif)
    static let label = Font.system(.subheadline)
    static let action = Font.system(.headline)

    static let pad: CGFloat = 28
    static let minTarget: CGFloat = 44
}

/// A word button: actions are plain words, never icon-only or boxed, at least 44 points tall.
/// Prominent words use the accent; others use the ink color. A chosen word (Kept) is underlined in the accent.
/// A disabled word fades to the muted color.
struct WordButton: View {
    let title: String
    var prominent = false
    var chosen = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.action)
                .foregroundStyle(!isEnabled ? Theme.muted : (prominent ? Theme.accent : Theme.ink))
                .underline(chosen, color: Theme.accent)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
    }
}

/// A problem, shown in ink with its first sentence in semibold. The accent is kept for actions.
struct ProblemText: View {
    let message: String
    var font: Font = .body

    var body: some View {
        let split = message.range(of: ". ")
        let lead = split.map { String(message[..<$0.upperBound]) } ?? message
        let rest = split.map { String(message[$0.upperBound...]) } ?? ""
        Text("\(Text(lead).fontWeight(.semibold))\(rest)")
            .font(font)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A text field drawn as a single underline, never a box.
struct UnderlinedField: View {
    let placeholder: String
    @Binding var text: String
    var accessibilityLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField(placeholder, text: $text)
                .font(Theme.writing)
                .foregroundStyle(Theme.ink)
                .frame(minHeight: Theme.minTarget)
                .accessibilityLabel(accessibilityLabel)
            Theme.muted.frame(height: 1).accessibilityHidden(true)
        }
    }
}

/// A place heading at the top of Notes and Family, in serif like the rest of the page.
struct PlaceHeading: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.heading)
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 40)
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

enum Dates {
    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    static func relative(_ date: Date, now: Date = Date()) -> String {
        Ago.phrase(from: date, to: now)
    }

    static func monthYear(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }

    static func whenCopied(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }
}
