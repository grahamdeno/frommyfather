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
                        AppLockToggle()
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
        store.familyPreviewRequested = true
        store.openFamilyFromSettings = true
    }
}

/// A native App lock switch. Turning it on still asks for Face ID or the passcode first.
struct AppLockToggle: View {
    @Environment(NotebookStore.self) private var store
    @State private var working = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.AppLock.body(store.unlockMethodName))
                .font(.body)
                .foregroundStyle(Theme.ink)
            PaperCard {
                Toggle(isOn: lockBinding) {
                    Text(Copy.AppLock.turnOn(store.unlockMethodName))
                        .font(Theme.action)
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.accent)
                .disabled(working)
                .frame(minHeight: Theme.minTarget)
            }
            if let message = store.appLockMessage {
                ProblemText(message: message, font: Theme.label)
            }
        }
    }

    private var lockBinding: Binding<Bool> {
        Binding(
            get: { store.appLockEnabled },
            set: { on in
                working = true
                Task {
                    await store.setAppLock(on)
                    working = false
                }
            }
        )
    }
}

/// Settings, as a word in each tab's navigation bar.
struct SettingsToolbar: ViewModifier {
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // A word, like every other action in the app.
                    Button(Copy.Settings.open) {
                        isPresented = true
                    }
                    .font(Theme.label.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("settings-button")
                }
            }
            .sheet(isPresented: $isPresented) { SettingsView() }
    }
}

extension View {
    func settingsToolbar(isPresented: Binding<Bool>) -> some View {
        modifier(SettingsToolbar(isPresented: isPresented))
    }
}
