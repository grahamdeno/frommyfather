import NotebookCore
import SwiftUI

/// One job: read what came back, or start writing.
struct HomeView: View {
    @Environment(NotebookStore.self) private var store
    @State private var writing: NoteKind?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let notice = store.notice {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(notice).font(.body).foregroundStyle(Theme.accent)
                            WordButton(title: Copy.Home.dismiss) { store.dismissNotice() }
                        }
                    }
                    if let last = store.lastExport,
                       (last.problem != nil && last.problem != .checking) || (last.problem == nil && last.place == .onThisPhone) {
                        NavigationLink(value: Destination.family) {
                            Text(Copy.Home.familyProblem)
                                .font(Theme.label)
                                .foregroundStyle(Theme.accent)
                                .frame(maxWidth: .infinity, minHeight: Theme.minTarget, alignment: .leading)
                        }
                    }
                    ReturnedNote()
                    VStack(spacing: 12) {
                        WordButton(title: Copy.Home.morning, prominent: true) { writing = .morning }
                        WordButton(title: Copy.Home.evening, prominent: true) { writing = .evening }
                        WordButton(title: Copy.Home.note) { writing = .free }
                    }
                    VStack(spacing: 12) {
                        NavigationLink(value: Destination.notes) { LinkRow(title: Copy.Home.allNotes) }
                        NavigationLink(value: Destination.family) { LinkRow(title: Copy.Home.family) }
                    }
                }
                .padding(Theme.pad)
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(Copy.appName)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .notes: NotesListView()
                case .family: FamilyView()
                }
            }
            .sheet(item: $writing) { kind in
                WriteView(kind: kind, editing: nil)
            }
        }
    }

    enum Destination: Hashable {
        case notes, family
    }
}

extension NoteKind: @retroactive Identifiable {
    public var id: String { rawValue }
}

struct LinkRow: View {
    let title: String

    var body: some View {
        HStack {
            Text(title).font(Theme.action).foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.muted).accessibilityHidden(true)
        }
        .frame(minHeight: Theme.minTarget)
        .contentShape(Rectangle())
    }
}

struct ReturnedNote: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let note = store.returned {
                Text(Copy.Home.returnedHeading(Dates.relative(note.createdAt)))
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
                if let parts = store.parts(of: note) {
                    NoteText(parts: parts, selectable: note.audience == .forThem)
                } else {
                    Text(Copy.Home.privateLocked).font(Theme.reading).foregroundStyle(Theme.muted)
                    UnlockButton()
                }
            } else if store.privateNotesWaiting() {
                Text(Copy.Home.privateWaiting).font(Theme.reading).foregroundStyle(Theme.muted)
                UnlockButton()
            } else {
                Text(Copy.Home.emptyReturn)
                    .font(Theme.reading)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Unlock, with the reason shown if the phone has no passcode.
struct UnlockButton: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WordButton(title: Copy.Notes.unlock) { Task { await store.unlockPrivate() } }
            if let message = store.unlockMessage {
                Text(message).font(Theme.label).foregroundStyle(Theme.accent)
            }
        }
    }
}

/// Shows a note's parts: each label in small type, then its text in the reading serif.
/// Private notes can't be selected, so their text isn't copied to the clipboard (which Universal Clipboard shares).
struct NoteText: View {
    let parts: [NotePart]
    var selectable = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if let label = part.label {
                            Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        if selectable {
                            Text(text).font(Theme.reading).foregroundStyle(Theme.ink).textSelection(.enabled)
                        } else {
                            Text(text).font(Theme.reading).foregroundStyle(Theme.ink)
                        }
                    }
                }
            }
        }
    }
}
