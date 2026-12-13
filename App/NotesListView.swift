import NotebookCore
import SwiftUI

/// Every note, newest first, under year and month headings. Each keeps its shape: a short line reads like a saying, a
/// long note shows its title.
struct NotesListView: View {
    @Environment(NotebookStore.self) private var store

    struct MonthGroup: Identifiable {
        let start: Date
        let notes: [Note]
        let startsYear: Bool
        var id: Date { start }
    }

    /// Notes grouped by month, newest month first; `startsYear` marks the first month shown for each year.
    private var months: [MonthGroup] {
        let cal = Calendar.current
        var groups: [Date: [Note]] = [:]
        for note in store.originalsNewestFirst {
            let start = cal.dateInterval(of: .month, for: note.createdAt)?.start ?? note.createdAt
            groups[start, default: []].append(note)
        }
        var lastYear: Int?
        return groups.keys.sorted(by: >).map { start in
            let year = cal.component(.year, from: start)
            defer { lastYear = year }
            return MonthGroup(start: start, notes: groups[start] ?? [], startsYear: year != lastYear)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                PlaceHeading(text: Copy.Notes.title).padding(.bottom, 12)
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
                ForEach(months) { group in
                    if group.startsYear {
                        Text(String(Calendar.current.component(.year, from: group.start)))
                            .font(Theme.sectionHeading)
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 28)
                    }
                    Text(group.start.formatted(.dateTime.month(.wide)))
                        .font(Theme.label.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityLabel(Dates.monthYear(group.start))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 16)
                    ForEach(group.notes) { note in
                        NavigationLink {
                            NoteDetailView(noteID: note.id)
                        } label: {
                            NoteRow(note: note)
                        }
                        .buttonStyle(.plain)
                        Rule()
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Notes.title)
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct NoteRow: View {
    @Environment(NotebookStore.self) private var store
    let note: Note
    var showsDate = true

    private var meta: String {
        var bits = [showsDate ? Dates.long(note.createdAt) : note.createdAt.formatted(date: .omitted, time: .shortened)]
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
                    Text(text).font(Theme.reading).foregroundStyle(Theme.ink)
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
                            KeepButton(note: note)
                            WordButton(title: Copy.Notes.edit) { editing = true }
                        }
                        if store.keepTip, note.isKept {
                            Text(Copy.Home.keptHint).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        // Delete sits apart from the other words, so it is never one slip from Edit.
                        WordButton(title: Copy.Notes.delete) { confirmDelete = true }
                            .padding(.top, 20)
                        if let error = store.saveError {
                            ProblemText(message: error, font: Theme.label)
                        }
                    } else if store.privateUnlocked {
                        // Unlocked but unreadable (its key isn't on this phone): it can still be deleted.
                        Text(Copy.Notes.cannotOpen).font(Theme.reading).foregroundStyle(Theme.muted)
                        WordButton(title: Copy.Notes.delete) { confirmDelete = true }
                        if let error = store.saveError {
                            ProblemText(message: error, font: Theme.label)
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
        .navigationTitle(note.map { Dates.long($0.createdAt) } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editing) {
            if let note { WriteView(editing: note) }
        }
        .sheet(isPresented: $answering) {
            if let note { AnswerView(original: note) }
        }
        .onChange(of: store.appLocked) { _, locked in if locked { confirmDelete = false } }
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
