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
    @State private var finished = false
    @State private var confirmCloseNoKey = false
    @FocusState private var bodyFocused: Bool

    private var draftKey: String { NotebookStore.draftKey(editing: editing) }
    private var isLegacy: Bool { !legacyParts.isEmpty }
    private var isAnswerToPrivate: Bool {
        guard let parent = editing?.replyTo else { return false }
        return store.notebook.notes.first { $0.id == parent }?.audience == .private
    }
    private var effectiveAudience: Audience { isAnswerToPrivate ? .private : audience }
    /// True when the text came from a note that is private on disk: its draft is sealed whatever the picker says.
    private var mustSeal: Bool { isAnswerToPrivate || editing?.audience == .private }
    private var showsPrivate: Bool { store.privateUnlocked || effectiveAudience == .private || mustSeal }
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
                } else {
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
            if now != .active, prepared, !finished, !draftLocked, !isLegacy, hasChanges {
                store.storeDraft(draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "", mustSeal: mustSeal)
            }
        }
        .onChange(of: audience) { _, now in
            // Choosing Private after the app has been away doesn't put the lock cover up straight away.
            if now == .private, store.privateUnlocked || !mustSeal { epoch = store.lockEpoch }
        }
        .onChange(of: store.lockEpoch) { _, _ in bodyFocused = false }
        .onChange(of: store.privateUnlocked) { _, unlocked in
            guard unlocked else { return }
            epoch = store.lockEpoch
            if draftLocked { restoreDraft(merging: true) }
        }
        .privacyCover(showsPrivate: showsPrivate, openedAtEpoch: epoch, close: closeFromCover)
        // Nothing can be discarded from behind the app lock: open questions close when it comes up.
        .onChange(of: store.appLocked) { _, locked in
            if locked { confirmDiscard = false; confirmCloseNoKey = false }
        }
        .confirmationDialog(Copy.Write.closeLockedNoKey, isPresented: $confirmCloseNoKey, titleVisibility: .visible) {
            Button(Copy.Write.closeAnyway, role: .destructive) { finish() }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
        .interactiveDismissDisabled(true)
        .confirmationDialog(
            editing == nil ? Copy.Write.discardNote : Copy.Write.discardChanges,
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button(Copy.Write.discard, role: .destructive) {
                // A private draft still waiting behind Unlock is never discarded with this page.
                if !draftLocked { store.clearDraft(draftKey) }
                finish()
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
            WritingActions(saveTitle: Copy.Write.save, canSave: !Note.isBlank(parts), cancel: cancel, save: save)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
        .background(Theme.ground)
    }

    private func cancel() {
        if hasChanges && !Note.isBlank(parts) {
            confirmDiscard = true
        } else {
            if !draftLocked { store.clearDraft(draftKey) }
            finish()
        }
    }

    private func finish() {
        finished = true
        dismiss()
    }

    /// Leaving from the lock cover keeps the writing as a sealed draft. When it can't be kept (no key yet, an old
    /// morning or evening note, or new text typed while another draft waits), it asks first.
    private func closeFromCover() {
        let unsaved = hasChanges && !Note.isBlank(parts)
        if !draftLocked && !isLegacy && store.canSealDrafts {
            if unsaved {
                store.storeDraft(draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "", mustSeal: true)
            }
            finish()
        } else if unsaved {
            confirmCloseNoKey = true
        } else {
            finish()
        }
    }

    private func keepDraft() {
        // While a private draft waits behind Unlock, new typing isn't drafted, so it can't replace that draft.
        guard prepared, !finished, !draftLocked, !isLegacy else { return }
        if !hasChanges {
            store.clearDraft(draftKey)
            return
        }
        store.keepDraft(draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "", mustSeal: mustSeal)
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

    /// Brings back a kept draft. With `merging`, anything typed while the draft waited behind Unlock goes after it,
    /// and the page becomes Private, so nothing is lost and nothing private is shared.
    private func restoreDraft(merging: Bool = false) {
        guard !isLegacy else { return }
        switch store.draft(draftKey) {
        case .none:
            draftLocked = false
        case .locked:
            draftLocked = true
        case let .ready(savedAudience, savedText, savedTitle):
            let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            draftLocked = false
            if merging && !typed.isEmpty && typed != startText.trimmingCharacters(in: .whitespacesAndNewlines) {
                text = savedText + "\n\n" + text
                if !isAnswerToPrivate { audience = .private }
            } else {
                text = savedText
                if !isAnswerToPrivate { audience = savedAudience }
                if !savedTitle.isEmpty { title = savedTitle }
            }
            if merging && title.isEmpty { title = savedTitle }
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
            // Saving an edit replaces the text any waiting draft of it held, so that draft goes too.
            if !draftLocked || editing != nil { store.clearDraft(draftKey) }
            Haptics.saved()
            finish()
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
