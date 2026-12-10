import NotebookCore
import SwiftUI

/// Writing a new note, or editing one. A blank page: no prompts. A title is offered once a note runs long.
/// Old morning and evening notes are edited with their own labelled parts.
struct WriteView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let editing: Note?

    @State private var text = ""
    @State private var legacyParts: [NotePart] = []
    @State private var title = ""
    @State private var audience: Audience = .forThem
    @State private var prepared = false
    @FocusState private var bodyFocused: Bool

    private var isLegacy: Bool { !legacyParts.isEmpty }
    private var isAnswerToPrivate: Bool {
        guard let parent = editing?.replyTo else { return false }
        return store.notebook.notes.first { $0.id == parent }?.audience == .private
    }
    private var parts: [NotePart] { isLegacy ? legacyParts : [NotePart(text: text)] }
    private var showsTitle: Bool {
        guard editing?.isAnswer != true, !isLegacy else { return false }
        return !title.isEmpty || Note.looksLong(text)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if showsTitle {
                        VStack(alignment: .leading, spacing: 6) {
                            if title.isEmpty {
                                Text(Copy.Write.titleOffer).font(Theme.label).foregroundStyle(Theme.muted)
                            }
                            TextField(Copy.Write.titlePlaceholder, text: $title)
                                .font(Theme.title)
                                .foregroundStyle(Theme.ink)
                                .frame(minHeight: Theme.minTarget)
                                .accessibilityLabel(Copy.Write.titlePlaceholder)
                            Rule()
                        }
                    }
                    if isLegacy {
                        ForEach(legacyParts.indices, id: \.self) { index in
                            VStack(alignment: .leading, spacing: 6) {
                                if let label = legacyParts[index].label {
                                    Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                                }
                                TextField(Copy.Write.promptPlaceholder, text: $legacyParts[index].text, axis: .vertical)
                                    .font(Theme.reading)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2...)
                                    .accessibilityLabel(legacyParts[index].label ?? Copy.Write.bodyLabel)
                            }
                        }
                    } else {
                        TextField(Copy.Home.writePlaceholder, text: $text, axis: .vertical)
                            .font(Theme.reading)
                            .lineSpacing(4)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(12...)
                            .focused($bodyFocused)
                            .accessibilityLabel(Copy.Write.bodyLabel)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { footer }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(editing == nil ? Copy.Write.newTitle : Copy.Write.editTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.Write.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Write.save) { save() }
                        .fontWeight(.semibold)
                        .disabled(Note.isBlank(parts))
                }
            }
            .onAppear(perform: prepare)
            .onChange(of: store.privateUnlocked) { _, unlocked in
                // An open edit of a private note closes when private notes lock (the app went to the background).
                if !unlocked, editing?.audience == .private { dismiss() }
            }
        }
        .interactiveDismissDisabled(!Note.isBlank(parts))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Rule()
            if let error = store.saveError {
                Text(error).font(Theme.label).foregroundStyle(Theme.accent)
            }
            if isAnswerToPrivate {
                Text(Copy.Answer.privateNote).font(Theme.label).foregroundStyle(Theme.muted)
            } else {
                AudiencePicker(audience: $audience)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
        .background(Theme.ground)
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        store.clearSaveError()
        guard let editing else {
            bodyFocused = true
            return
        }
        // A private note that can't be opened (locked, or its key missing) is never edited blank.
        guard let existing = store.parts(of: editing) else {
            dismiss()
            return
        }
        audience = editing.audience
        title = store.title(of: editing) ?? ""
        if existing.count == 1, existing[0].label == nil {
            text = existing[0].text
        } else {
            legacyParts = existing
        }
    }

    private func save() {
        let saved: Bool
        let chosenTitle = showsTitle ? title : nil
        if let editing {
            saved = store.update(editing.id, audience: audience, parts: parts, title: chosenTitle)
        } else {
            saved = store.add(audience: audience, parts: parts, title: chosenTitle)
        }
        if saved {
            Haptics.saved()
            dismiss()
        }
    }
}

/// For them or Private, as two words. The chosen one is underlined in the accent.
struct AudiencePicker: View {
    @Binding var audience: Audience

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 28) {
                option(Copy.Write.forThem, .forThem)
                option(Copy.Write.privateLabel, .private)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Copy.Write.audienceLabel)
            Text(Copy.Write.audienceHint).font(.footnote).foregroundStyle(Theme.muted)
        }
    }

    private func option(_ title: String, _ value: Audience) -> some View {
        Button { audience = value } label: {
            Text(title)
                .font(.system(.body).weight(audience == value ? .semibold : .medium))
                .foregroundStyle(audience == value ? Theme.ink : Theme.muted)
                .underline(audience == value, color: Theme.accent)
                .frame(minHeight: Theme.minTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(audience == value ? [.isSelected] : [])
    }
}

enum Haptics {
    @MainActor static func saved() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
