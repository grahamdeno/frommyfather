import NotebookCore
import SwiftUI

/// The three places in the app, switched by plain words at the bottom. All three stay alive, so each keeps its
/// scroll position and open note; tapping the current word again goes back to its top.
struct MainView: View {
    enum Place: Hashable, CaseIterable { case today, notes, family }
    @Environment(NotebookStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var place: Place = .today
    @State private var resets: [Place: Int] = [:]

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(Place.allCases, id: \.self) { target in
                    placeView(target)
                        .id(resets[target, default: 0])
                        .opacity(place == target ? 1 : 0)
                        .allowsHitTesting(place == target)
                        .accessibilityHidden(place != target)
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
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)
        }
        .background(Theme.ground.ignoresSafeArea())
        .onAppear { if place == .today { store.showToday() } }
        .onChange(of: place) { _, now in if now == .today { store.showToday() } }
        .onChange(of: phase) { _, now in if now == .active, place == .today { store.showToday() } }
        .onChange(of: store.appLocked) { _, locked in if !locked, place == .today { store.showToday() } }
    }

    @ViewBuilder private func placeView(_ target: Place) -> some View {
        switch target {
        case .today: HomeView(goToFamily: { place = .family })
        case .notes: NavigationStack { NotesListView() }
        case .family: NavigationStack { FamilyView() }
        }
    }

    private func tab(_ title: String, _ target: Place) -> some View {
        Button {
            if place == target {
                resets[target, default: 0] += 1
            } else {
                place = target
            }
        } label: {
            Text(title)
                .font(.system(.subheadline).weight(place == target ? .semibold : .medium))
                .foregroundStyle(place == target ? Theme.ink : Theme.muted)
                .underline(place == target, color: Theme.accent)
                .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer()
        .accessibilityAddTraits(place == target ? [.isSelected] : [])
    }
}

/// Today: the note that came back, a blank line to write on, and what was written today.
struct HomeView: View {
    @Environment(NotebookStore.self) private var store
    var goToFamily: () -> Void
    @State private var writing = false
    @State private var answering: Note?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let notice = store.notice {
                        VStack(alignment: .leading, spacing: 4) {
                            ProblemText(message: notice)
                            WordButton(title: Copy.Home.dismiss) { store.dismissNotice() }
                        }
                    }
                    if let last = store.lastExport, last.problem != nil || last.place == .onThisPhone {
                        Button(action: goToFamily) {
                            ProblemText(message: Copy.Home.familyProblem, font: Theme.label)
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
                                .font(Theme.placeholder)
                                .foregroundStyle(Theme.muted)
                            if store.originalsNewestFirst.count < 5 {
                                Text(Copy.Home.writeHint)
                                    .font(Theme.label)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Copy.Home.writePlaceholder)
                    WrittenToday()
                }
                .padding(.horizontal, 28)
                .padding(.top, 40)
                .padding(.bottom, 24)
            }
            .background(Theme.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationTitle(Copy.Tabs.today)
        }
        .sheet(isPresented: $writing) { WriteView(editing: nil) }
        .sheet(item: $answering) { note in AnswerView(original: note) }
    }
}

/// The notes written today, as rows that open the note.
struct WrittenToday: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        let notes = store.writtenToday()
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.Home.writtenToday)
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
                ForEach(notes) { note in
                    NavigationLink {
                        NoteDetailView(noteID: note.id)
                    } label: {
                        NoteRow(note: note, showsDate: false)
                    }
                    .buttonStyle(.plain)
                    Rule()
                }
            }
        }
    }
}

struct ReturnedNote: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var answer: (Note) -> Void
    @State private var shownID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let note = store.returned {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Home.returnedHeading(Dates.relative(note.createdAt)))
                        .font(.system(.subheadline).weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(Dates.long(note.createdAt))
                        .font(Theme.label)
                        .foregroundStyle(Theme.muted)
                }
                if let parts = store.parts(of: note) {
                    if let title = store.title(of: note) {
                        Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                    }
                    NoteText(parts: parts, selectable: note.audience == .forThem, large: true, collapsible: true)
                    let count = store.answers(to: note).count
                    if count > 0 {
                        Text(Copy.Notes.answers(count)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                    ActionRow {
                        WordButton(title: Copy.Home.answer, prominent: true) { answer(note) }
                        KeepButton(note: note)
                    }
                    if store.keepTip, note.isKept {
                        Text(Copy.Home.keptHint).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                } else {
                    Text(Copy.Home.privateLocked).font(Theme.reading).foregroundStyle(Theme.muted)
                    UnlockButton()
                }
            } else if store.privateNotesWaiting() {
                Text(Copy.Home.privateWaiting).font(Theme.reading).foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
                UnlockButton()
            } else {
                Text(Copy.Home.emptyReturn)
                    .font(Theme.reading)
                    .foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(store.returnedID == nil || shownID == store.returnedID ? 1 : 0)
        .onAppear(perform: arrive)
        .onChange(of: store.returnedID) { _, _ in arrive() }
    }

    /// The day's note settles in with a quiet fade. With Reduce Motion on, it simply appears.
    private func arrive() {
        guard shownID != store.returnedID else { return }
        if reduceMotion {
            shownID = store.returnedID
        } else {
            withAnimation(.easeOut(duration: 0.6)) { shownID = store.returnedID }
        }
    }
}

/// Keep, or Kept underlined. Kept notes come back more often.
struct KeepButton: View {
    @Environment(NotebookStore.self) private var store
    let note: Note

    var body: some View {
        WordButton(title: note.isKept ? Copy.Home.kept : Copy.Home.keep, chosen: note.isKept) {
            store.toggleKeep(note.id)
        }
        .accessibilityLabel(Copy.Home.keep)
        .accessibilityValue(note.isKept ? Copy.Home.kept : "")
        .accessibilityHint(Copy.Home.keptHint)
        .sensoryFeedback(.selection, trigger: note.isKept)
    }
}

/// Unlock, with the reason shown if the phone has no passcode or the key is missing.
struct UnlockButton: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WordButton(title: store.appLocked ? Copy.AppLock.unlock : Copy.Notes.unlock, prominent: true) {
                Task { await store.unlockPrivate() }
            }
            if let message = store.unlockMessage {
                ProblemText(message: message, font: Theme.label)
            }
        }
    }
}

/// Shows a note's parts, sized by shape: a short note reads large, a long one reads at body size with space between
/// its paragraphs. With `collapsible`, a long note shows its opening and a Read on word.
/// Old morning and evening notes keep their labels.
/// Private notes can't be selected, so their text isn't copied to the clipboard (which Universal Clipboard shares).
struct NoteText: View {
    let parts: [NotePart]
    var selectable = true
    var large = false
    var collapsible = false
    @State private var expanded = false

    private static let shortLimit = 280
    private static let previewLimit = 600

    private var totalLength: Int { parts.reduce(0) { $0 + $1.text.count } }
    private var isShort: Bool {
        parts.count == 1 && totalLength <= Self.shortLimit && !parts[0].text.trimmingCharacters(in: .whitespacesAndNewlines).contains("\n")
    }
    private var collapsed: Bool { collapsible && !expanded && totalLength > Self.previewLimit + 200 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(visibleParts.enumerated()), id: \.offset) { _, part in
                VStack(alignment: .leading, spacing: 4) {
                    if let label = part.label {
                        Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(paragraphs(part.text).enumerated()), id: \.offset) { _, paragraph in
                            if selectable {
                                line(paragraph).textSelection(.enabled)
                            } else {
                                line(paragraph)
                            }
                        }
                    }
                }
            }
            if collapsed {
                WordButton(title: Copy.Home.readOn) { expanded = true }
            }
        }
    }

    /// The parts to show; when collapsed, only up to about `previewLimit` characters, ending at a paragraph.
    private var visibleParts: [NotePart] {
        let nonEmpty = parts.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard collapsed else { return nonEmpty }
        var shown: [NotePart] = []
        var used = 0
        for part in nonEmpty {
            var kept: [String] = []
            for paragraph in paragraphs(part.text) {
                if used > 0 && used + paragraph.count > Self.previewLimit { break }
                kept.append(paragraph)
                used += paragraph.count
            }
            if !kept.isEmpty { shown.append(NotePart(label: part.label, text: kept.joined(separator: "\n"))) }
            if used >= Self.previewLimit { break }
        }
        return shown
    }

    private func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(isShort ? (large ? Theme.returned : Theme.reading) : Theme.writing)
            .lineSpacing(isShort ? 4 : 3)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}
