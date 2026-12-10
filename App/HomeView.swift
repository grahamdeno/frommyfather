import NotebookCore
import SwiftUI

/// The three places in the app, switched by plain words at the bottom.
struct MainView: View {
    enum Place: Hashable { case today, notes, family }
    @State private var place: Place = .today

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch place {
                case .today: HomeView(goToFamily: { place = .family })
                case .notes: NavigationStack { NotesListView() }
                case .family: NavigationStack { FamilyView() }
                }
            }
            .frame(maxHeight: .infinity)
            Rule()
            HStack {
                tab(Copy.Tabs.today, .today)
                Spacer()
                tab(Copy.Tabs.notes, .notes)
                Spacer()
                tab(Copy.Tabs.family, .family)
            }
            .padding(.horizontal, 36)
            .padding(.top, 4)
        }
        .background(Theme.ground.ignoresSafeArea())
    }

    private func tab(_ title: String, _ target: Place) -> some View {
        Button { place = target } label: {
            Text(title)
                .font(.system(.subheadline).weight(place == target ? .semibold : .medium))
                .foregroundStyle(place == target ? Theme.ink : Theme.muted)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(place == target ? [.isSelected] : [])
    }
}

/// Today: the note that came back, and a blank line to write on.
struct HomeView: View {
    @Environment(NotebookStore.self) private var store
    var goToFamily: () -> Void
    @State private var writing = false
    @State private var answering: Note?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if let notice = store.notice {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(notice).font(.body).foregroundStyle(Theme.accent)
                        WordButton(title: Copy.Home.dismiss) { store.dismissNotice() }
                    }
                }
                if let last = store.lastExport, last.problem != nil || last.place == .onThisPhone {
                    Button(action: goToFamily) {
                        Text(Copy.Home.familyProblem)
                            .font(Theme.label)
                            .foregroundStyle(Theme.accent)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: Theme.minTarget, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                ReturnedNote(answer: { answering = $0 })
                Rule()
                Button { writing = true } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Copy.Home.writePlaceholder)
                            .font(.system(.title2, design: .serif))
                            .foregroundStyle(Theme.muted)
                        Text(Copy.Home.writeHint)
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.Home.writePlaceholder)
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .sheet(isPresented: $writing) { WriteView(editing: nil) }
        .sheet(item: $answering) { note in AnswerView(original: note) }
    }
}

struct ReturnedNote: View {
    @Environment(NotebookStore.self) private var store
    var answer: (Note) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let note = store.returned {
                Eyebrow(text: Copy.Home.cameBack)
                Text(Copy.Home.returnedHeading(Dates.relative(note.createdAt)))
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                if let parts = store.parts(of: note) {
                    if let title = store.title(of: note) {
                        Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                    }
                    NoteText(parts: parts, selectable: note.audience == .forThem, large: true)
                    let count = store.answers(to: note).count
                    if count > 0 {
                        Text(Copy.Notes.answers(count)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 28) {
                        WordButton(title: Copy.Home.answer, prominent: true) { answer(note) }
                        WordButton(title: note.isKept ? Copy.Home.kept : Copy.Home.keep) { store.toggleKeep(note.id) }
                            .accessibilityHint(Copy.Home.keptHint)
                    }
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

/// Unlock, with the reason shown if the phone has no passcode or the key is missing.
struct UnlockButton: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WordButton(title: Copy.Notes.unlock, prominent: true) { Task { await store.unlockPrivate() } }
            if let message = store.unlockMessage {
                Text(message).font(Theme.label).foregroundStyle(Theme.accent)
            }
        }
    }
}

/// Shows a note's parts. Old morning and evening notes keep their labels; new notes are one part.
/// Private notes can't be selected, so their text isn't copied to the clipboard (which Universal Clipboard shares).
struct NoteText: View {
    let parts: [NotePart]
    var selectable = true
    var large = false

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
                            line(text).textSelection(.enabled)
                        } else {
                            line(text)
                        }
                    }
                }
            }
        }
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(large ? Theme.returned : Theme.reading)
            .lineSpacing(4)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}
