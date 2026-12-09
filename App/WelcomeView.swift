import SwiftUI

struct WelcomeView: View {
    @Environment(NotebookStore.self) private var store
    @State private var name = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(Copy.Welcome.title)
                    .font(Theme.heading)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(Copy.Welcome.lead)
                    .font(Theme.reading)
                    .foregroundStyle(Theme.ink)
                Text(Copy.Welcome.body)
                    .font(.body)
                    .foregroundStyle(Theme.muted)
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.Welcome.nameLabel)
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                    TextField(Copy.Welcome.namePlaceholder, text: $name)
                        .font(Theme.writing)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .padding(12)
                        .frame(minHeight: Theme.minTarget)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.rule))
                        .accessibilityLabel(Copy.Welcome.nameLabel)
                }
                WordButton(title: Copy.Welcome.start, prominent: true) {
                    store.start(familyName: name)
                }
            }
            .padding(Theme.pad)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
