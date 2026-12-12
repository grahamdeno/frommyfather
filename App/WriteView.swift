import NotebookCore
import SwiftUI

/// Writing a new note, or editing one. A blank page: no prompts. A title is offered once a note runs long.
/// Old morning and evening notes are edited with their own labelled parts.
/// Unsaved writing is kept as a draft, sealed when private, so neither Cancel nor leaving the app loses it.
struct WriteView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize

    let editing: Note?

    @State private var text = ""
    @State private var legacyParts: [NotePart] = []
    @State private var title = ""
    @State private var audience: Audience = .forThem
    @State private var prepared = false
    @State private var startText = ""
    @State private var startTitle = ""
    @State private var startAudience: Audience = .forThem
    @State private var draftLocked = false
    @State private var confirmDiscard = false
    @State private var epoch = 0
    @FocusState private var bodyFocused: Bool

    private var draftKey: String { NotebookStore.draftKey(editing: editing) }
    private var isLegacy: Bool { !legacyParts.isEmpty }
    private var isAnswerToPrivate: Bool {
        guard let parent = editing?.replyTo else { return false }
        return store.notebook.notes.first { $0.id == parent }?.audience == .private
    }
    private var effectiveAudience: Audience { isAnswerToPrivate ? .private : audience }
    private var parts: [NotePart] { isLegacy ? legacyParts : [NotePart(text: text)] }
    private var showsTitle: Bool {
        guard editing?.isAnswer != true, !isLegacy else { return false }
        return !title.isEmpty || Note.looksLong(text)
    }
    private var hasChanges: Bool {
        if isLegacy { return true }
        return text != startText || title != startTitle || audience != startAudience
    }
    private var pageDate: String { Dates.long(editing?.createdAt ?? Date()) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(editing == nil ? pageDate : "\(Copy.Write.editTitle) · \(pageDate)")
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
                if draftLocked {
                    Text(Copy.Write.privateDraftLocked).font(Theme.reading).foregroundStyle(Theme.ink)
                    UnlockButton()
                }
                if showsTitle {
                    VStack(alignment: .leading, spacing: 6) {
                        if title.isEmpty {
                            Text(Copy.Write.titleOffer).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        TextField(Copy.Write.titlePlaceholder, text: $title)
                            .font(Theme.title)
                            .foregroundStyle(Theme.ink)
                            .frame(minHeight: Theme.minTarget)
                            .writingToolsBehavior(.disabled)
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
                                .writingToolsBehavior(.disabled)
                                .accessibilityLabel(legacyParts[index].label ?? Copy.Write.bodyLabel)
                        }
                    }
                } else if !draftLocked {
                    TextField(Copy.Home.writePlaceholder, text: $text, axis: .vertical)
                        .font(Theme.reading)
                        .lineSpacing(4)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(12...)
                        .focused($bodyFocused)
                        .writingToolsBehavior(.disabled)
                        .accessibilityLabel(Copy.Write.bodyLabel)
                }
                // Hints live with the page, not in the footer, so the footer never covers the writing.
                if isAnswerToPrivate {
                    Text(Copy.Answer.privateNote).font(Theme.label).foregroundStyle(Theme.muted)
                } else {
                    if typeSize.isAccessibilitySize { AudiencePicker(audience: $audience) }
                    AudienceHint(audience: audience)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { footer }
        .background(Theme.ground.ignoresSafeArea())
        .onAppear(perform: prepare)
        .onChange(of: text) { _, _ in keepDraft() }
        .onChange(of: title) { _, _ in keepDraft() }
        .onChange(of: audience) { _, _ in keepDraft() }
        .onChange(of: phase) { _, now in
            if now != .active, prepared, !draftLocked, !isLegacy {
                store.storeDraft(draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "")
            }
        }
        .onChange(of: store.privateUnlocked) { _, unlocked in
            guard unlocked else { return }
            epoch = store.lockEpoch
            if draftLocked { restoreDraft() }
        }
        .privacyCover(showsPrivate: effectiveAudience == .private, openedAtEpoch: epoch)
        .interactiveDismissDisabled(true)
        .confirmationDialog(
            editing == nil ? Copy.Write.discardNote : Copy.Write.discardChanges,
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button(Copy.Write.discard, role: .destructive) {
                store.clearDraft(draftKey)
                dismiss()
            }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Rule()
            if let error = store.saveError {
                ProblemText(message: error, font: Theme.label)
            }
            if !isAnswerToPrivate && !typeSize.isAccessibilitySize {
                AudiencePicker(audience: $audience)
            }
            WritingActions(saveTitle: Copy.Write.save, canSave: !Note.isBlank(parts) && !draftLocked, cancel: cancel, save: save)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
        .background(Theme.ground)
    }

    private func cancel() {
        if hasChanges && !Note.isBlank(parts) {
            confirmDiscard = true
        } else {
            store.clearDraft(draftKey)
            dismiss()
        }
    }

    private func keepDraft() {
        guard prepared, !draftLocked, !isLegacy else { return }
        if !hasChanges {
            store.clearDraft(draftKey)
            return
        }
        store.keepDraft(draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "")
    }

    private func prepare() {
        guard !prepared else { return }
        store.clearSaveError()
        epoch = store.lockEpoch
        if let editing {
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
        startText = text
        startTitle = title
        startAudience = audience
        restoreDraft()
        prepared = true
        if editing == nil && !draftLocked { bodyFocused = true }
    }

    private func restoreDraft() {
        guard !isLegacy else { return }
        switch store.draft(draftKey) {
        case .none:
            draftLocked = false
        case .locked:
            draftLocked = true
        case let .ready(savedAudience, savedText, savedTitle):
            draftLocked = false
            text = savedText
            title = savedTitle
            if !isAnswerToPrivate { audience = savedAudience }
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
            store.clearDraft(draftKey)
            Haptics.saved()
            dismiss()
        }
    }
}

/// For them or Private, as two words. The chosen one is underlined in the accent.
struct AudiencePicker: View {
    @Binding var audience: Audience

    var body: some View {
        ActionRow {
            option(Copy.Write.forThem, .forThem)
            option(Copy.Write.privateLabel, .private)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Write.audienceLabel)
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

/// What the chosen audience means, in one line.
struct AudienceHint: View {
    let audience: Audience
    var body: some View {
        Text(audience == .forThem ? Copy.Write.forThemHint : Copy.Write.privateHint)
            .font(.footnote)
            .foregroundStyle(Theme.muted)
    }
}

/// Cancel and Save as words at the bottom of a writing sheet, within thumb reach. They stack at large text sizes.
struct WritingActions: View {
    let saveTitle: String
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                WordButton(title: Copy.Write.cancel, action: cancel)
                Spacer()
                WordButton(title: saveTitle, prominent: true, action: save).disabled(!canSave)
            }
            VStack(alignment: .leading, spacing: 0) {
                WordButton(title: saveTitle, prominent: true, action: save).disabled(!canSave)
                WordButton(title: Copy.Write.cancel, action: cancel)
            }
        }
    }
}

enum Haptics {
    /// A soft tap on save: the moment is quiet, not a celebration.
    @MainActor static func saved() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
}
