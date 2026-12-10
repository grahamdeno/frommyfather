import NotebookCore
import SwiftUI

/// Every note, newest first. Each keeps its shape: a short line reads like a saying, a long note shows its title.
struct NotesListView: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if store.notebook.notes.contains(where: { $0.audience == .private }) {
                    if store.privateUnlocked {
                        WordButton(title: Copy.Notes.lock) { store.lockPrivate() }
                    } else {
                        UnlockButton()
                    }
                }
                if store.originalsNewestFirst.isEmpty {
                    Text(Copy.Notes.empty).font(Theme.reading).foregroundStyle(Theme.muted).padding(.top, 12)
                }
                ForEach(store.originalsNewestFirst) { note in
                    NavigationLink {
                        NoteDetailView(noteID: note.id)
                    } label: {
                        NoteRow(note: note)
                    }
                    .buttonStyle(.plain)
                    Rule()
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Notes.title)
    }
}

struct NoteRow: View {
    @Environment(NotebookStore.self) private var store
    let note: Note

    private var meta: String {
        var bits = [Dates.long(note.createdAt)]
        if note.audience == .private { bits.append(Copy.Write.privateLabel) }
        if note.isKept { bits.append(Copy.Home.kept) }
        return bits.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(meta).font(Theme.label).foregroundStyle(Theme.muted)
            if let parts = store.parts(of: note) {
                let text = parts.map(\.text).first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
                if let title = store.title(of: note) {
                    Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                    Text(text).font(Theme.writing).foregroundStyle(Theme.ink).lineLimit(3)
                } else if parts.count == 1, !text.contains("\n"), text.count <= 160 {
                    // A short line reads like a saying.
                    Text(text).font(.system(.title3, design: .serif).italic()).foregroundStyle(Theme.ink)
                } else {
                    Text(text).font(Theme.writing).foregroundStyle(Theme.ink).lineLimit(4)
                }
                let count = store.answers(to: note).count
                if count > 0 {
                    Text(Copy.Notes.answers(count)).font(Theme.label).foregroundStyle(Theme.muted)
                }
            } else {
                Text(Copy.Notes.privateRow).font(Theme.writing).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Theme.minTarget, alignment: .leading)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
    }
}

struct NoteDetailView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let noteID: UUID
    @State private var editing = false
    @State private var answering = false
    @State private var confirmDelete = false

    private var note: Note? { store.notebook.notes.first { $0.id == noteID } }

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: 20) {
                    Text(Dates.long(note.createdAt) + (note.audience == .private ? " · \(Copy.Write.privateLabel)" : ""))
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                    if let parts = store.parts(of: note) {
                        if let title = store.title(of: note) {
                            Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                        }
                        NoteText(parts: parts, selectable: note.audience == .forThem)
                        if note.editedAt != nil {
                            Text(Copy.Notes.edited).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        AnswersList(note: note, editable: true)
                        ActionRow {
                            WordButton(title: Copy.Home.answer, prominent: true) { answering = true }
                            WordButton(title: note.isKept ? Copy.Home.kept : Copy.Home.keep) { store.toggleKeep(note.id) }
                            WordButton(title: Copy.Notes.edit) { editing = true }
                            WordButton(title: Copy.Notes.delete) { confirmDelete = true }
                        }
                        if let error = store.saveError {
                            Text(error).font(Theme.label).foregroundStyle(Theme.accent)
                        }
                    } else if store.privateUnlocked {
                        // Unlocked but unreadable (its key isn't on this phone): it can still be deleted.
                        Text(Copy.Notes.cannotOpen).font(Theme.reading).foregroundStyle(Theme.muted)
                        WordButton(title: Copy.Notes.delete) { confirmDelete = true }
                        if let error = store.saveError {
                            Text(error).font(Theme.label).foregroundStyle(Theme.accent)
                        }
                    } else {
                        UnlockButton()
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .sheet(isPresented: $editing) {
            if let note { WriteView(editing: note) }
        }
        .sheet(isPresented: $answering) {
            if let note { AnswerView(original: note) }
        }
        .confirmationDialog(deleteMessage, isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(Copy.Notes.delete, role: .destructive) {
                if store.delete(noteID) { dismiss() }
            }
        }
        .onAppear { store.clearSaveError() }
    }

    private var deleteMessage: String {
        guard let note, !store.answers(to: note).isEmpty else { return Copy.Notes.deleteConfirm }
        return Copy.Notes.deleteWithAnswers
    }
}
