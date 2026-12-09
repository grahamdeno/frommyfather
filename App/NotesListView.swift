import NotebookCore
import SwiftUI

struct NotesListView: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        List {
            if store.notebook.notes.contains(where: { $0.audience == .private }) {
                Section {
                    if store.privateUnlocked {
                        Button(Copy.Notes.lock) { store.lockPrivate() }
                            .frame(minHeight: Theme.minTarget)
                    } else {
                        Button(Copy.Notes.unlock) { Task { await store.unlockPrivate() } }
                            .frame(minHeight: Theme.minTarget)
                        if let message = store.unlockMessage {
                            Text(message).font(Theme.label).foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            if store.notebook.notes.isEmpty {
                Text(Copy.Notes.empty).foregroundStyle(Theme.muted)
            }
            ForEach(store.notesNewestFirst) { note in
                NavigationLink {
                    NoteDetailView(noteID: note.id)
                } label: {
                    NoteRow(note: note)
                }
                .listRowBackground(Theme.ground)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Notes.title)
    }
}

struct NoteRow: View {
    @Environment(NotebookStore.self) private var store
    let note: Note

    private var preview: String {
        guard let parts = store.parts(of: note) else { return Copy.Notes.privateRow }
        return parts.map(\.text).first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Dates.long(note.createdAt) + (note.audience == .private ? " · \(Copy.Write.privateLabel)" : ""))
                .font(Theme.label)
                .foregroundStyle(Theme.muted)
            Text(preview)
                .font(Theme.writing)
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
        }
        .padding(.vertical, 6)
        .frame(minHeight: Theme.minTarget)
    }
}

struct NoteDetailView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let noteID: UUID
    @State private var editing = false
    @State private var confirmDelete = false

    private var note: Note? { store.notebook.notes.first { $0.id == noteID } }

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: 20) {
                    Text(Dates.long(note.createdAt))
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                    if let parts = store.parts(of: note) {
                        NoteText(parts: parts, selectable: note.audience == .forThem)
                        if note.editedAt != nil {
                            Text(Copy.Notes.edited).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        HStack(spacing: 12) {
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
                .padding(Theme.pad)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .sheet(isPresented: $editing) {
            if let note {
                WriteView(kind: note.kind, editing: note)
            }
        }
        .confirmationDialog(Copy.Notes.deleteConfirm, isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(Copy.Notes.delete, role: .destructive) {
                if store.delete(noteID) { dismiss() }
            }
        }
        .onAppear { store.clearSaveError() }
    }
}
