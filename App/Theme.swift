import NotebookCore
import SwiftUI

/// Design tokens. Source of truth: docs/design-system/README.md.
/// Paper and ink: warm light ground, deep indigo ink, one Prussian accent. System serif (New York) for writing and
/// reading, system sans for labels. All text uses Dynamic Type styles so it grows with the person's text size.
enum Theme {
    static let ground = Color("Ground")
    static let paper = Color("PaperElevated")
    static let ink = Color("Ink")
    static let muted = Color("Muted")
    static let accent = Color("AccentColor")
    static let danger = Color("Danger")
    static let slate = Color("Slate")
    static let rule = Color("Rule")

    static let reading = Font.system(.title3, design: .serif)
    /// Short notes read large; long ones read at body size so lines stay a comfortable length.
    static let returned = Font.system(.title2, design: .serif)
    static let placeholder = Font.system(.title3, design: .serif)
    static let sectionHeading = Font.system(.title2, design: .serif).weight(.medium)
    static let title = Font.system(.title2, design: .serif).weight(.medium)
    static let writing = Font.system(.body, design: .serif)
    static let heading = Font.system(.largeTitle, design: .serif)
    static let timeVoice = Font.system(.subheadline, design: .serif).italic()
    static let label = Font.system(.subheadline)
    static let action = Font.system(.headline)

    static let pad: CGFloat = 28
    static let padAccessible: CGFloat = 20
    static let minTarget: CGFloat = 44
    static let cardRadius: CGFloat = 16
    /// Extra scroll space so the last line clears the floating iOS 26 tab bar.
    static let tabClearance: CGFloat = 96
    /// Comfortable reading and writing measure on iPad and Mac.
    static let readingMeasure: CGFloat = 680

    static func horizontalPad(for size: DynamicTypeSize) -> CGFloat {
        size.isAccessibilitySize ? padAccessible : pad
    }
}

/// Horizontal page padding: 28 pt, or 20 pt at accessibility text sizes so lines stay readable.
struct PagePadding: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    func body(content: Content) -> some View {
        content.padding(.horizontal, Theme.horizontalPad(for: typeSize))
    }
}

/// Centers a page on wide screens so long-form writing stays a comfortable line length.
struct ReadingColumn: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: Theme.readingMeasure, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    func pagePadding() -> some View { modifier(PagePadding()) }
    func readingColumn() -> some View { modifier(ReadingColumn()) }
}

/// Gentle press: opacity and a small scale. Reduce Motion keeps the opacity change and drops the scale.
struct InkButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A word button: actions are words, at least 44 points tall. Prominent words use the accent; others use the ink.
/// A chosen word is underlined in the accent. A disabled word fades to the muted color.
struct WordButton: View {
    let title: String
    var prominent = false
    var chosen = false
    var destructive = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.action)
                .foregroundStyle(foreground)
                .underline(chosen, color: Theme.accent)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
    }

    private var foreground: Color {
        if !isEnabled { return Theme.muted }
        if destructive { return Theme.danger }
        return prominent ? Theme.accent : Theme.ink
    }
}

/// A filled action with a word, at least 44 pt tall. Used for the day's main write and return actions.
struct FilledButton: View {
    let title: String
    var systemImage: String? = nil
    var fill: Color = Theme.accent
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(Theme.action)
            }
            .foregroundStyle(labelColor)
            .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
            .padding(.horizontal, 16)
            .background(isEnabled ? fill : Theme.muted.opacity(0.35), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(InkButtonStyle())
        .disabled(!isEnabled)
    }

    /// White on the light-mode accent; dark ink on the lighter dark-mode accent, so both meet AA.
    private var labelColor: Color {
        scheme == .dark ? Theme.ground : Color.white
    }
}

/// A quieter filled action, used beside a primary one.
struct SoftButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(Theme.action)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
            .padding(.horizontal, 16)
            .background(Theme.slate, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(InkButtonStyle())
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
            .padding(.top, 12)
    }
}

/// A row of word actions that wraps into a column when the text is too large to fit on one line.
struct ActionRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { content }
            VStack(alignment: .leading, spacing: 8) { content }
        }
    }
}

/// A thin rule between sections.
struct Rule: View {
    var body: some View {
        Theme.rule.frame(height: 1).accessibilityHidden(true)
    }
}

/// Lifted paper for a returned note, a writing sheet, or a family status card.
struct PaperCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }
}

enum Dates {
    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    /// A short date that stays on one line beside Scan page: "Sat, Dec 19, 2026".
    /// "today, 9:14 PM", "yesterday, 9:14 PM", or "Dec 3, 9:14 PM", for when a draft was started.
    static func draftWhen(_ date: Date, now: Date = Date()) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return "today, " + time }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "yesterday, " + time
        }
        return date.formatted(.dateTime.month(.abbreviated).day()) + ", " + time
    }

    static func compact(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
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

    static func todayLine(_ date: Date = Date()) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }
}
