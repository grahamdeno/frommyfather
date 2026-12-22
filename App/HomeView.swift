import NotebookCore
import SwiftUI

/// The three places in the app: a native tab bar with Today, Notes and Family.
struct MainView: View {
    enum Place: Hashable, CaseIterable { case today, notes, family }
    @Environment(NotebookStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var place: Place = .today
    @ScaledMetric(relativeTo: .body) private var bannerClearance: CGFloat = 64

    var body: some View {
        TabView(selection: $place) {
            Tab(Copy.Tabs.today, systemImage: "sun.horizon", value: Place.today) {
                HomeView(goToFamily: { place = .family })
            }
            Tab(Copy.Tabs.notes, systemImage: "book", value: Place.notes) {
                NavigationStack { NotesListView() }
            }
            Tab(Copy.Tabs.family, systemImage: "person.2", value: Place.family) {
                NavigationStack { FamilyView() }
            }
        }
        .sensoryFeedback(.selection, trigger: place)
        .background(Theme.ground.ignoresSafeArea())
        .onAppear { if place == .today { store.showToday() } }
        .onChange(of: place) { _, now in if now == .today { store.showToday() } }
        .onChange(of: phase) { _, now in if now == .active, place == .today { store.showToday() } }
        .onChange(of: store.appLocked) { _, locked in if !locked, place == .today { store.showToday() } }
        .onChange(of: store.openFamilyFromSettings) { _, open in
            if open {
                place = .family
                store.openFamilyFromSettings = false
            }
        }
        .overlay(alignment: .bottom) {
            // Clear of the tab bar at every text size.
            VStack(spacing: 8) {
                DiscardUndoBanner()
                DeleteUndoBanner()
            }
            .padding(.bottom, bannerClearance)
        }
        // The app lock closes any print or share sheet, which UIKit shows above every cover.
        .onChange(of: store.appLocked) { _, locked in if locked { BookPrint.closeAll() } }
        .onChange(of: phase) { _, now in
            if now != .active, store.appLockEnabled { BookPrint.closeAll() }
        }
    }
}

/// Today: the note that came back, a place to write, and what was written today.
struct HomeView: View {
    @Environment(NotebookStore.self) private var store
    var goToFamily: () -> Void
    @State private var writing = false
    @State private var answering: Note?
    @State private var openedNote: UUID?
    @State private var settingsOpen = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    todayHeader
                    if let year = store.annualCheckInYear {
                        AnnualCheckInBanner(year: year, goToFamily: goToFamily)
                    }
                    if store.showLockOffer {
                        LockOfferBanner()
                    }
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
                        .buttonStyle(InkButtonStyle())
                    }
                    if store.originalsNewestFirst.isEmpty {
                        dayOne
                    } else {
                        ReturnedNote(answer: { answering = $0 }, open: { openedNote = $0.id })
                        writeBlock
                    }
                    WrittenToday()
                }
                .readingColumn()
                .pagePadding()
                .padding(.top, 12)
                .padding(.bottom, Theme.tabClearance)
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(Copy.Tabs.today)
            .navigationBarTitleDisplayMode(.inline)
            .settingsToolbar(isPresented: $settingsOpen)
            .navigationDestination(item: $openedNote) { id in
                NoteDetailView(noteID: id)
            }
        }
        .sheet(isPresented: $writing) { WriteView(editing: nil) }
        .sheet(item: $answering) { note in AnswerView(original: note) }
        .onAppear {
            if ScreenshotSeed.openWrite { writing = true }
            if ScreenshotSeed.openSettings { settingsOpen = true }
        }
        .onChange(of: store.reopenDiscardedWrite) { _, reopen in
            if reopen {
                writing = true
                store.consumeReopenDiscardedWrite()
            }
        }
        .onChange(of: store.reopenDiscardedAnswerID) { _, id in
            if let id, let note = store.visibleNotes.first(where: { $0.id == id }) {
                answering = note
                store.consumeReopenDiscardedAnswer()
            }
        }
        .accessibilityIdentifier("today-screen")
    }

    private var todayHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(Dates.todayLine())
                .font(Theme.label)
                .foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if store.savedBanner {
                Text(Copy.Home.saved)
                    .font(Theme.label.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.slate, in: Capsule())
                    .accessibilityAddTraits(.isStaticText)
                    .transition(.opacity)
            }
        }
    }

    private var dayOne: some View {
        VStack(alignment: .leading, spacing: 16) {
            FilledButton(title: Copy.Home.writeNew, systemImage: "pencil") { writing = true }
                .accessibilityIdentifier("write-new-note")
            Text(Copy.Home.emptyReturn)
                .font(Theme.reading)
                .foregroundStyle(Theme.muted)
        }
    }

    /// Facts about the unfinished note, never its text: when it was started, its length, or that it is private.
    private var draftLine: String? {
        guard let summary = store.newDraftSummary() else { return nil }
        let when = summary.keptAt.map { Dates.draftWhen($0) }
        if summary.isPrivate { return Copy.Home.privateDraftLine(when) }
        return Copy.Home.draftLine(when, words: summary.words ?? 0)
    }

    private var writeBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            FilledButton(title: Copy.Home.writeNew, systemImage: "pencil") { writing = true }
                .accessibilityIdentifier("write-new-note")
            if store.hasUnfinishedNewDraft {
                Button { writing = true } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Copy.Home.continueDraft)
                                .font(Theme.action)
                                .foregroundStyle(Theme.ink)
                            if let line = draftLine {
                                Text(line)
                                    .font(Theme.label)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: Theme.minTarget, alignment: .leading)
                    .background(Theme.slate, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(InkButtonStyle())
            }
        }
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
                        HStack(alignment: .top) {
                            NoteRow(note: note, showsDate: false)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .padding(.top, 22)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(InkButtonStyle())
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
    var open: (Note) -> Void
    @State private var shownID: UUID?
    @State private var page = 0

    /// Same-day notes from earlier years, with the day's chosen note always first, so page 1 is the note that came
    /// back and unlocking never changes what is shown first.
    private var anniversaryNotes: [Note] {
        let notes = store.anniversaryNotes()
        guard let chosen = store.returned, notes.contains(where: { $0.id == chosen.id }) else {
            return store.returned == nil ? notes : []
        }
        return [chosen] + notes.filter { $0.id != chosen.id }
    }

    private var displayed: Note? {
        let notes = anniversaryNotes
        if notes.count > 1 {
            let index = min(max(page, 0), notes.count - 1)
            return notes[index]
        }
        return store.returned
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let note = displayed {
                PaperCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Copy.Home.returnedHeading(Dates.relative(note.createdAt)))
                                    .font(Theme.timeVoice)
                                    .foregroundStyle(Theme.ink)
                                    .accessibilityAddTraits(.isHeader)
                                Text(Dates.long(note.createdAt))
                                    .font(Theme.label)
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if anniversaryNotes.count > 1 {
                                Text(Copy.Home.anniversaryPage(page + 1, of: anniversaryNotes.count))
                                    .font(Theme.label)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        if let parts = store.parts(of: note) {
                            Button { open(note) } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    if let title = store.title(of: note) {
                                        Text(title).font(Theme.title).foregroundStyle(Theme.ink)
                                    }
                                    NoteText(parts: parts, selectable: false, large: true, collapsible: true)
                                    let count = store.answers(to: note).count
                                    if count > 0 {
                                        HStack(spacing: 4) {
                                            Text(Copy.Notes.answers(count))
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .font(Theme.label)
                                        .foregroundStyle(Theme.accent)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(InkButtonStyle())
                            .accessibilityHint(Copy.Home.openReturned)
                            ActionRow {
                                FilledButton(title: Copy.Home.writeBack, systemImage: "arrowshape.turn.up.left") { answer(note) }
                                SoftButton(title: note.isKept ? Copy.Home.returning : Copy.Home.returnMore, systemImage: "bookmark") {
                                    store.toggleKeep(note.id)
                                }
                            }
                            if store.keepTip, note.isKept {
                                Text(Copy.Home.keptHint).font(Theme.label).foregroundStyle(Theme.muted)
                            }
                        } else {
                            Text(Copy.Home.privateLocked).font(Theme.reading).foregroundStyle(Theme.muted)
                            UnlockButton()
                        }
                        if anniversaryNotes.count > 1 {
                            HStack {
                                WordButton(title: Copy.Home.earlierAnniversary) {
                                    page = min(page + 1, anniversaryNotes.count - 1)
                                }
                                .disabled(page >= anniversaryNotes.count - 1)
                                Spacer()
                                WordButton(title: Copy.Home.laterAnniversary) {
                                    page = max(page - 1, 0)
                                }
                                .disabled(page <= 0)
                            }
                        }
                    }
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
        .onChange(of: store.returnedID) { _, _ in
            page = 0
            arrive()
        }
        .sensoryFeedback(.selection, trigger: page)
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
        .accessibilityLabel(Copy.Home.returnMore)
        .accessibilityValue(note.isKept ? Copy.Home.returning : "")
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

/// Quiet once-a-year check-in after 1 January, when notes exist from the year that ended.
struct AnnualCheckInBanner: View {
    @Environment(NotebookStore.self) private var store
    let year: Int
    var goToFamily: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.Home.yearComplete(year))
                .font(Theme.reading)
                .foregroundStyle(Theme.ink)
            ActionRow {
                WordButton(title: Copy.Family.preview, prominent: true) {
                    store.familyPreviewRequested = true
                    goToFamily()
                }
                WordButton(title: Copy.Settings.saveBackup) {
                    _ = BackupShare.present(notebook: store.notebookForExport)
                }
                WordButton(title: Copy.Home.yearCheckInDismiss) { store.dismissAnnualCheckIn() }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Face ID offered once after the first saved note, never on Welcome.
struct LockOfferBanner: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.Home.lockOffer(store.unlockMethodName))
                .font(Theme.reading)
                .foregroundStyle(Theme.ink)
            AppLockChoice(offer: true)
            WordButton(title: Copy.Home.lockOfferNotNow) { store.dismissLockOffer() }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Brief undo after discarding an unsaved draft.
struct DiscardUndoBanner: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        if store.discardedDraft != nil {
            HStack {
                Text(Copy.Home.discarded)
                    .font(Theme.action)
                    .foregroundStyle(Theme.paper)
                Spacer()
                Button(Copy.Home.undoDiscard) { store.undoDiscard() }
                    .font(Theme.action)
                    .foregroundStyle(Theme.paper)
                    .frame(minHeight: Theme.minTarget)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.ink, in: Capsule())
            .padding(.horizontal, 20)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

/// Brief undo after a delete.
struct DeleteUndoBanner: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        if store.pendingDeleteMessage != nil {
            HStack {
                Text(Copy.Notes.deleted)
                    .font(Theme.action)
                    .foregroundStyle(Theme.paper)
                Spacer()
                Button(Copy.Notes.undo) { store.undoDelete() }
                    .font(Theme.action)
                    .foregroundStyle(Theme.paper)
                    .frame(minHeight: Theme.minTarget)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.ink, in: Capsule())
            .padding(.horizontal, 20)
            .transition(.move(edge: .bottom).combined(with: .opacity))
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
