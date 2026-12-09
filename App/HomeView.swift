import KeptCore
import SwiftUI

/// One job: read what came back, or start writing.
struct HomeView: View {
    @Environment(NotebookStore.self) private var store
    @State private var writing: NoteKind?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ReturnedNote()
                    VStack(spacing: 12) {
                        WordButton(title: Copy.Home.morning, prominent: true) { writing = .morning }
                        WordButton(title: Copy.Home.evening, prominent: true) { writing = .evening }
                        WordButton(title: Copy.Home.note) { writing = .free }
                    }
                    if let error = store.saveError {
                        Text(error).font(Theme.label).foregroundStyle(Theme.accent)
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
                    NoteText(parts: parts)
                } else {
                    Text(Copy.Home.privateLocked).font(Theme.reading).foregroundStyle(Theme.muted)
                    WordButton(title: Copy.Notes.unlock) { Task { await store.unlockPrivate() } }
                }
            } else {
                Text(Copy.Home.emptyReturn)
                    .font(Theme.reading)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shows a note's parts: each label in small type, then its text in the reading serif.
struct NoteText: View {
    let parts: [NotePart]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                let text = part.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if let label = part.label {
                            Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                        Text(text).font(Theme.reading).foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }
}
