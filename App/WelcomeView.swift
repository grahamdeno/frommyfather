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
                    Text(Copy.Welcome.whoSees)
                        .font(Theme.action)
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(Copy.Welcome.whoSeesBody)
                        .font(.body)
                        .foregroundStyle(Theme.muted)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.Welcome.nameLabel)
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                    UnderlinedField(placeholder: Copy.Welcome.namePlaceholder, text: $name, accessibilityLabel: Copy.Welcome.nameLabel)
                        .textContentType(.name)
                        .submitLabel(.done)
                }
                WordButton(title: Copy.Welcome.start, prominent: true) {
                    store.start(familyName: name)
                }
            }
            .readingColumn()
            .pagePadding()
            .padding(.top, 40)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.ground.ignoresSafeArea())
    }
}
