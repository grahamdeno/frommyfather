import SwiftUI

/// App lock, the name on the notes, and backup. Opened from the gear on Today, Notes, and Family.
struct SettingsView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PlaceHeading(text: Copy.Settings.title)
                    section(Copy.Settings.lockHeading) {
                        AppLockChoice(offer: false)
                    }
                    section(Copy.Settings.nameHeading) {
                        UnderlinedField(
                            placeholder: Copy.Welcome.namePlaceholder,
                            text: $name,
                            accessibilityLabel: Copy.Family.nameLabel
                        )
                        .onSubmit { saveName() }
                    }
                    section(Copy.Settings.backupHeading) {
                        Text(Copy.Settings.backupBody)
                            .font(.body)
                            .foregroundStyle(Theme.ink)
                        BackupButton()
                        SoftButton(title: Copy.Family.preview, action: openFamilyPreview)
                            .accessibilityHint(Copy.Family.previewHint)
                    }
                }
                .readingColumn()
                .pagePadding()
                .padding(.bottom, 24)
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Settings.done) {
                        saveName()
                        dismiss()
                    }
                }
            }
        }
        .onAppear { name = store.notebook.familyName ?? "" }
        .onDisappear { saveName() }
        .privacyCover(showsPrivate: false)
        .accessibilityIdentifier("settings-sheet")
    }

    private func section<Content: View>(_ heading: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading)
                .font(Theme.action)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != (store.notebook.familyName ?? "") else { return }
        store.setFamilyName(trimmed)
    }

    private func openFamilyPreview() {
        dismiss()
        store.openFamilyFromSettings = true
    }
}

/// A restrained gear with the word Settings for VoiceOver. Shown on the three main places.
struct SettingsButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape")
                .font(.body.weight(.medium))
                .foregroundStyle(Theme.ink)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityLabel(Copy.Settings.open)
        .accessibilityIdentifier("settings-button")
    }
}
