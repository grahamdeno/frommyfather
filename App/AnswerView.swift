import NotebookCore
import SwiftUI

/// Answering a past note. The original never changes; answers stack under it, dated.
struct AnswerView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let original: Note

    @State private var text = ""
    @State private var audience: Audience = .forThem
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(Dates.long(original.createdAt)).font(Theme.label).foregroundStyle(Theme.muted)
                    if let title = store.title(of: original) {
                        Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                    }
                    if let parts = store.parts(of: original) {
                        NoteText(parts: parts, selectable: original.audience == .forThem)
                    }
                    AnswersList(note: original)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.Answer.answered(Copy.Answer.now)).font(Theme.label).foregroundStyle(Theme.muted)
                        TextField(Copy.Answer.placeholder, text: $text, axis: .vertical)
                            .font(Theme.reading)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(4...)
                            .focused($focused)
                            .accessibilityLabel(Copy.Answer.label)
                    }
                    .padding(.leading, 16)
                    .overlay(alignment: .leading) { Theme.accent.frame(width: 2).accessibilityHidden(true) }
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Rule()
                    if let error = store.saveError {
                        Text(error).font(Theme.label).foregroundStyle(Theme.accent)
                    }
                    if original.audience == .private {
                        Text(Copy.Answer.privateNote).font(Theme.label).foregroundStyle(Theme.muted)
                    } else {
                        AudiencePicker(audience: $audience)
                    }
                    Text(Copy.Answer.hint).font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 8)
                .background(Theme.ground)
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(Copy.Answer.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.Write.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Answer.save) {
                        if store.answer(original, audience: audience, text: text) {
                            Haptics.saved()
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                store.clearSaveError()
                audience = original.audience
                focused = true
            }
            .onChange(of: store.privateUnlocked) { _, unlocked in
                if !unlocked, original.audience == .private { dismiss() }
            }
        }
        .interactiveDismissDisabled(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                        if let parts = store.parts(of: answer) {
                            NoteText(parts: parts, selectable: answer.audience == .forThem)
                            if editable {
                                ActionRow {
                                    WordButton(title: Copy.Notes.edit) { editingAnswer = answer }
                                    WordButton(title: Copy.Notes.delete) { deletingAnswer = answer }
                                }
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
            .confirmationDialog(
                Copy.Answer.deleteConfirm,
                isPresented: Binding(get: { deletingAnswer != nil }, set: { if !$0 { deletingAnswer = nil } }),
                titleVisibility: .visible
            ) {
                Button(Copy.Notes.delete, role: .destructive) {
                    if let answer = deletingAnswer { store.delete(answer.id) }
                    deletingAnswer = nil
                }
            }
        }
    }
}
