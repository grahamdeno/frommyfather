import NotebookCore
import SwiftUI

/// Every note, newest first, under year and month headings. Search and quiet filters sit at the top.
struct NotesListView: View {
    @Environment(NotebookStore.self) private var store
    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var detailID: UUID?
    @State private var answering: Note?

    enum Filter: String, CaseIterable, Identifiable {
        case all, kept, answered, privateOnly
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: return Copy.Notes.filterAll
            case .kept: return Copy.Notes.filterKept
            case .answered: return Copy.Notes.filterAnswered
            case .privateOnly: return Copy.Notes.filterPrivate
            }
        }
    }

    struct MonthGroup: Identifiable {
        let start: Date
        let notes: [Note]
        let startsYear: Bool
        var id: Date { start }
    }

    private var filtered: [Note] {
        store.originalsNewestFirst.filter { note in
            switch filter {
            case .all: break
            case .kept: if !note.isKept { return false }
            case .answered: if store.answers(to: note).isEmpty { return false }
            case .privateOnly: if note.audience != .private { return false }
            }
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return true }
            if note.audience == .private && store.parts(of: note) == nil {
                return Copy.Notes.privateRow.localizedCaseInsensitiveContains(trimmed)
            }
            let title = store.title(of: note) ?? ""
            let body = store.parts(of: note)?.map(\.text).joined(separator: " ") ?? ""
            return title.localizedCaseInsensitiveContains(trimmed) || body.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Notes grouped by month, newest month first; `startsYear` marks the first month shown for each year.
    private var months: [MonthGroup] {
        let cal = Calendar.current
        var groups: [Date: [Note]] = [:]
        for note in filtered {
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

    private var years: [Int] {
        NoteYears.years(in: filtered)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                PlaceHeading(text: Copy.Notes.title)
                    .padding(.bottom, 12)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Theme.ground)
                filterPills
                    .padding(.bottom, 8)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Theme.ground)
                if years.count >= 2 {
                    yearJumpBar(proxy: proxy)
                        .padding(.bottom, 8)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Theme.ground)
                }
                if store.notebook.notes.contains(where: { $0.audience == .private }) {
                    Group {
                        if store.privateUnlocked {
                            WordButton(title: Copy.Notes.lock) { store.lockPrivate() }
                        } else {
                            UnlockButton()
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Theme.ground)
                }
                if filtered.isEmpty {
                    Text(Copy.Notes.empty).font(Theme.reading).foregroundStyle(Theme.muted).padding(.top, 12)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Theme.ground)
                }
                ForEach(months) { group in
                    if group.startsYear {
                        let year = Calendar.current.component(.year, from: group.start)
                        Text(String(year))
                            .font(Theme.sectionHeading)
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 28)
                            .id(year)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Theme.ground)
                    }
                    Text(group.start.formatted(.dateTime.month(.wide)))
                        .font(Theme.label.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .accessibilityLabel(Dates.monthYear(group.start))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 16)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Theme.ground)
                    ForEach(group.notes) { note in
                        NavigationLink {
                            NoteDetailView(noteID: note.id)
                        } label: {
                            HStack(alignment: .top) {
                                NoteRow(note: note)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.muted)
                                    .padding(.top, 22)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(InkButtonStyle())
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(Copy.Home.writeBack) { answering = note }
                            Button(note.isKept ? Copy.Home.returning : Copy.Home.returnMore) {
                                store.toggleKeep(note.id)
                            }
                        }
                        .contextMenu {
                            Button(Copy.Home.writeBack) { answering = note }
                            Button(note.isKept ? Copy.Home.returning : Copy.Home.returnMore) {
                                store.toggleKeep(note.id)
                            }
                        }
                        .accessibilityAction(named: Copy.Home.writeBack) { answering = note }
                        .accessibilityAction(named: Copy.Home.returnMore) { store.toggleKeep(note.id) }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Theme.ground)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .readingColumn()
            .pagePadding()
            .padding(.bottom, Theme.tabClearance)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Notes.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Copy.Notes.search)
        .accessibilityIdentifier("notes-screen")
        .navigationDestination(isPresented: Binding(
            get: { ScreenshotSeed.openDetail && detailID != nil },
            set: { if !$0 { detailID = nil } }
        )) {
            if let detailID { NoteDetailView(noteID: detailID) }
        }
        .onAppear {
            if ScreenshotSeed.openDetail {
                detailID = store.originalsNewestFirst.first?.id
            }
        }
        .sheet(item: $answering) { note in AnswerView(original: note) }
    }

    private func yearJumpBar(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(years, id: \.self) { year in
                    Button {
                        withAnimation { proxy.scrollTo(year, anchor: .top) }
                    } label: {
                        Text(String(year))
                            .font(Theme.label.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: Theme.minTarget)
                            .background(Theme.slate, in: Capsule())
                    }
                    .buttonStyle(InkButtonStyle())
                    .accessibilityLabel("\(Copy.Notes.jumpToYear) \(year)")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Notes.jumpToYear)
    }

    private var filterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Filter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.title)
                            .font(Theme.label.weight(filter == item ? .semibold : .medium))
                            .foregroundStyle(filter == item ? Theme.paper : Theme.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: Theme.minTarget)
                            .background(filter == item ? Theme.ink : Theme.slate, in: Capsule())
                    }
                    .buttonStyle(InkButtonStyle())
                    .accessibilityAddTraits(filter == item ? [.isSelected] : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: filter)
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

    private var note: Note? { store.visibleNotes.first { $0.id == noteID } }

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: 20) {
                    PaperCard {
                        VStack(alignment: .leading, spacing: 16) {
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
                            } else if store.privateUnlocked {
                                Text(Copy.Notes.cannotOpen).font(Theme.reading).foregroundStyle(Theme.muted)
                            } else {
                                UnlockButton()
                            }
                        }
                    }
                    if store.parts(of: note) != nil {
                        ActionRow {
                            FilledButton(title: Copy.Home.writeBack, systemImage: "arrowshape.turn.up.left") { answering = true }
                            SoftButton(title: Copy.Home.returnMore, systemImage: "bookmark") { store.toggleKeep(note.id) }
                            WordButton(title: Copy.Notes.edit) { editing = true }
                        }
                        if store.keepTip, note.isKept {
                            Text(Copy.Home.keptHint).font(Theme.label).foregroundStyle(Theme.muted)
                        }
                    }
                    if store.parts(of: note) != nil || store.privateUnlocked {
                        WordButton(title: Copy.Notes.delete, destructive: true) {
                            if store.delete(noteID) { dismiss() }
                        }
                        .padding(.top, 8)
                    }
                    if let error = store.saveError {
                        ProblemText(message: error, font: Theme.label)
                    }
                }
                .readingColumn()
                .pagePadding()
                .padding(.top, 12)
                .padding(.bottom, Theme.tabClearance)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Notes.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editing) {
            if let note { WriteView(editing: note) }
        }
        .sheet(isPresented: $answering) {
            if let note { AnswerView(original: note) }
        }
        .onAppear { store.clearSaveError() }
        .accessibilityIdentifier("note-detail")
    }
}
