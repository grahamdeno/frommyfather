import NotebookCore
import SwiftUI

/// Answering a past note. The note is shown as it is; answers stack under it, dated.
/// Unsaved writing is kept as a draft, sealed when private, so neither Cancel nor leaving the app loses it.
struct AnswerView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    let original: Note

    @State private var text = ""
    @State private var audience: Audience = .forThem
    @State private var prepared = false
    @State private var draftLocked = false
    @State private var confirmDiscard = false
    @State private var epoch = 0
    @State private var finished = false
    @State private var confirmCloseNoKey = false
    @FocusState private var focused: Bool

    private var draftKey: String { NotebookStore.draftKey(answering: original) }
    private var effectiveAudience: Audience { original.audience == .private ? .private : audience }
    private var mustSeal: Bool { original.audience == .private }
    /// Private answers to a For them note show in this sheet while unlocked, so it is covered then too.
    private var showsPrivate: Bool { store.privateUnlocked || effectiveAudience == .private }
    private var isBlank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(Dates.long(original.createdAt))
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
                if let title = store.title(of: original) {
                    Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                }
                if let parts = store.parts(of: original) {
                    NoteText(parts: parts, selectable: original.audience == .forThem)
                }
                AnswersList(note: original)
                if draftLocked {
                    Text(Copy.Write.privateDraftLocked).font(Theme.reading).foregroundStyle(Theme.ink)
                    UnlockButton()
                }
                Group {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.Answer.answeringNow).font(Theme.label).foregroundStyle(Theme.muted)
                        TextField(Copy.Answer.placeholder, text: $text, axis: .vertical)
                            .font(Theme.reading)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(4...)
                            .focused($focused)
                            .writingToolsBehavior(.disabled)
                            .accessibilityLabel(Copy.Answer.label)
                    }
                    .padding(.leading, 16)
                    .overlay(alignment: .leading) { Theme.accent.frame(width: 2).accessibilityHidden(true) }
                }
                // Hints live with the page, not in the footer, so the footer never covers the writing.
                VStack(alignment: .leading, spacing: 6) {
                    if original.audience == .private {
                        Text(Copy.Answer.privateNote).font(Theme.label).foregroundStyle(Theme.muted)
                    } else {
                        if typeSize.isAccessibilitySize { AudiencePicker(audience: $audience) }
                        AudienceHint(audience: audience)
                    }
                    Text(Copy.Answer.hint).font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .readingColumn()
            .pagePadding()
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Rule()
                if let error = store.saveError {
                    ProblemText(message: error, font: Theme.label)
                }
                if original.audience != .private && !typeSize.isAccessibilitySize {
                    AudiencePicker(audience: $audience)
                }
                WritingActions(saveTitle: Copy.Answer.save, canSave: !isBlank, cancel: cancel, save: save)
            }
            .pagePadding()
            .padding(.bottom, 8)
            .background(Theme.ground)
        }
        .background(Theme.ground.ignoresSafeArea())
        .onAppear(perform: prepare)
        .onChange(of: text) { _, _ in keepDraft() }
        .onChange(of: audience) { _, _ in keepDraft() }
        .onChange(of: phase) { _, now in
            if now != .active, prepared, !finished, !draftLocked, !isBlank {
                store.storeDraft(draftKey, audience: effectiveAudience, text: text, title: "", mustSeal: mustSeal)
            }
        }
        .onChange(of: audience) { _, now in
            if now == .private { epoch = store.lockEpoch }
        }
        .onChange(of: store.lockEpoch) { _, _ in focused = false }
        .onChange(of: store.privateUnlocked) { _, unlocked in
            guard unlocked else { return }
            epoch = store.lockEpoch
            if draftLocked { restoreDraft(merging: true) }
        }
        .privacyCover(showsPrivate: showsPrivate, openedAtEpoch: epoch, close: closeFromCover)
        .onChange(of: store.appLocked) { _, locked in
            if locked { confirmDiscard = false; confirmCloseNoKey = false }
        }
        .confirmationDialog(Copy.Write.closeLockedNoKey, isPresented: $confirmCloseNoKey, titleVisibility: .visible) {
            Button(Copy.Write.closeAnyway, role: .destructive) { finish() }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
        .interactiveDismissDisabled(!isBlank)
        .confirmationDialog(Copy.Write.discardAnswer, isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button(Copy.Write.discard, role: .destructive) {
                if !draftLocked {
                    store.holdDiscardedDraft(
                        key: draftKey,
                        audience: effectiveAudience,
                        text: text,
                        title: "",
                        createdAt: nil,
                        mustSeal: mustSeal
                    )
                    store.clearDraft(draftKey)
                }
                finish()
            }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
    }

    private func prepare() {
        guard !prepared else { return }
        store.clearSaveError()
        epoch = store.lockEpoch
        audience = original.audience
        restoreDraft()
        // Writing brought back by Undo discard comes straight from memory.
        if let held = store.takeRestoredDraft(for: draftKey) {
            draftLocked = false
            text = held.text ?? ""
            if original.audience != .private { audience = held.audience }
        }
        prepared = true
        if !draftLocked { focused = true }
    }

    /// Brings back a kept draft. With `merging`, anything typed while it waited behind Unlock goes after it, and
    /// the answer becomes Private.
    private func restoreDraft(merging: Bool = false) {
        switch store.draft(draftKey) {
        case .none:
            draftLocked = false
        case .locked:
            draftLocked = true
        case let .ready(savedAudience, savedText, _):
            draftLocked = false
            if merging && !isBlank {
                text = savedText + "\n\n" + text
                if original.audience != .private { audience = .private }
            } else {
                text = savedText
                if original.audience != .private { audience = savedAudience }
            }
        }
    }

    private func keepDraft() {
        // While a private draft waits behind Unlock, new typing isn't drafted, so it can't replace that draft.
        guard prepared, !finished, !draftLocked else { return }
        store.keepDraft(draftKey, audience: effectiveAudience, text: text, title: "", mustSeal: mustSeal)
    }

    private func cancel() {
        if isBlank {
            if !draftLocked { store.clearDraft(draftKey) }
            finish()
        } else {
            confirmDiscard = true
        }
    }

    private func finish() {
        finished = true
        dismiss()
    }

    private func closeFromCover() {
        if !draftLocked && store.canSealDrafts {
            if !isBlank {
                store.storeDraft(draftKey, audience: effectiveAudience, text: text, title: "", mustSeal: true)
            }
            finish()
        } else if !isBlank {
            confirmCloseNoKey = true
        } else {
            finish()
        }
    }

    private func save() {
        if store.answer(original, audience: audience, text: text) {
            if !draftLocked { store.clearDraft(draftKey) }
            Haptics.saved()
            finish()
        }
    }
}

/// The answers under a note, each dated, behind a thin rule. With `editable`, each answer can be edited or deleted.
struct AnswersList: View {
    @Environment(NotebookStore.self) private var store
    let note: Note
    var editable = false
    @State private var editingAnswer: Note?
    @State private var deletingAnswer: Note?

    var body: some View {
        let answers = store.answers(to: note)
        if !answers.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(answers) { answer in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.Answer.answered(Dates.long(answer.createdAt)) + (answer.audience == .private ? " · \(Copy.Write.privateLabel)" : ""))
                            .font(Theme.timeVoice)
                            .foregroundStyle(Theme.muted)
                        if let parts = store.parts(of: answer) {
                            NoteText(parts: parts, selectable: answer.audience == .forThem)
                            if editable {
                                // Delete sits apart from Edit, so it is never one slip away.
                                WordButton(title: Copy.Notes.edit) { editingAnswer = answer }
                                WordButton(title: Copy.Notes.delete, destructive: true) { deletingAnswer = answer }
                                    .padding(.top, 12)
                            }
                        } else {
                            Text(Copy.Notes.privateRow).font(Theme.reading).foregroundStyle(Theme.muted)
                        }
                    }
                }
            }
            .padding(.leading, 16)
            .overlay(alignment: .leading) { Theme.rule.frame(width: 2).accessibilityHidden(true) }
            .sheet(item: $editingAnswer) { answer in WriteView(editing: answer) }
            .onChange(of: store.appLocked) { _, locked in if locked { deletingAnswer = nil } }
            .confirmationDialog(
                Copy.Answer.deleteConfirm,
                isPresented: Binding(get: { deletingAnswer != nil }, set: { if !$0 { deletingAnswer = nil } }),
                titleVisibility: .visible,
                presenting: deletingAnswer
            ) { answer in
                Button(Copy.Notes.delete, role: .destructive) {
                    store.delete(answer.id)
                }
            }
        }
    }
}
