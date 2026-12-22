import AVFoundation
import NotebookCore
import PhotosUI
import SwiftUI
import UIKit

/// Writing a new note, or editing one. A blank page: no prompts. A title is offered once a note runs long.
/// Old morning and evening notes are edited with their own labelled parts.
/// Unsaved writing is kept as a draft, sealed when private, so neither Cancel nor leaving the app loses it.
struct WriteView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let editing: Note?

    @State private var text = ""
    @State private var legacyParts: [NotePart] = []
    @State private var title = ""
    @State private var audience: Audience = .forThem
    @State private var prepared = false
    @State private var startText = ""
    @State private var startTitle = ""
    @State private var startAudience: Audience = .forThem
    @State private var startDate = Date()
    @State private var createdAt = Date()
    @State private var draftLocked = false
    @State private var confirmDiscard = false
    @State private var epoch = 0
    @State private var finished = false
    @State private var confirmCloseNoKey = false
    @State private var pickingDate = false
    @State private var scanChoice = false
    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var cropImage: UIImage?
    @State private var scanNotice = false
    @State private var scannedOnce = false
    @State private var scanError: String?
    @State private var readingScan = false
    @State private var photoPick = false
    @State private var pickedDay = Date()
    @State private var cameraDenied = false
    @FocusState private var bodyFocused: Bool

    private var draftKey: String { NotebookStore.draftKey(editing: editing) }
    private var isLegacy: Bool { !legacyParts.isEmpty }
    private var isAnswerToPrivate: Bool {
        guard let parent = editing?.replyTo else { return false }
        return store.notebook.notes.first { $0.id == parent }?.audience == .private
    }
    private var effectiveAudience: Audience { isAnswerToPrivate ? .private : audience }
    /// True when the text came from a note that is private on disk: its draft is sealed whatever the picker says.
    private var mustSeal: Bool { isAnswerToPrivate || editing?.audience == .private }
    private var showsPrivate: Bool { store.privateUnlocked || effectiveAudience == .private || mustSeal }
    private var parts: [NotePart] { isLegacy ? legacyParts : [NotePart(text: text)] }
    private var showsTitle: Bool {
        guard editing?.isAnswer != true, !isLegacy else { return false }
        return !title.isEmpty || Note.looksLong(text)
    }
    private var hasChanges: Bool {
        if isLegacy { return true }
        return text != startText || title != startTitle || audience != startAudience || !Calendar.current.isDate(createdAt, inSameDayAs: startDate)
    }
    /// True once the writer moved the note to another day; only then is the date kept with the draft or changed on save.
    private var dayChanged: Bool { !Calendar.current.isDate(createdAt, inSameDayAs: startDate) }
    private var chosenDate: Date? { dayChanged ? createdAt : nil }
    private var pageDate: String { Dates.long(createdAt) }
    private var compactPageDate: String { Dates.compact(createdAt) }
    private var longWriting: Bool { Note.looksLong(text) || text.count > 280 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    dateAndScan
                    if scanNotice {
                        Text(Copy.Write.scanNotice)
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                    }
                    if let scanError {
                        ProblemText(message: scanError, font: Theme.label)
                    }
                    if draftLocked {
                        Text(Copy.Write.privateDraftLocked).font(Theme.reading).foregroundStyle(Theme.ink)
                        UnlockButton()
                    }
                    PaperCard {
                        VStack(alignment: .leading, spacing: 16) {
                            if showsTitle {
                                titleBlock
                                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                            }
                            if isLegacy {
                                ForEach(legacyParts.indices, id: \.self) { index in
                                    VStack(alignment: .leading, spacing: 6) {
                                        if let label = legacyParts[index].label {
                                            Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                                        }
                                        TextField(Copy.Write.promptPlaceholder, text: $legacyParts[index].text, axis: .vertical)
                                            .font(Theme.writing)
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(2...)
                                            .writingToolsBehavior(.disabled)
                                            .accessibilityLabel(legacyParts[index].label ?? Copy.Write.bodyLabel)
                                    }
                                }
                            } else {
                                TextField(Copy.Home.writePlaceholder, text: $text, axis: .vertical)
                                    .font(longWriting ? Theme.writing : Theme.reading)
                                    .lineSpacing(longWriting ? 3 : 4)
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(12...)
                                    .focused($bodyFocused)
                                    .writingToolsBehavior(.disabled)
                                    .accessibilityLabel(Copy.Write.bodyLabel)
                                    .accessibilityIdentifier("write-body")
                            }
                        }
                    }
                    if isAnswerToPrivate {
                        Text(Copy.Answer.privateNote).font(Theme.label).foregroundStyle(Theme.muted)
                    } else {
                        AudiencePicker(audience: $audience)
                        AudienceHint(audience: audience)
                    }
                }
                .readingColumn()
                .pagePadding()
                .padding(.top, 12)
                .padding(.bottom, 24)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: showsTitle)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.ground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.Write.cancel, action: cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Write.save, action: save)
                        .disabled(Note.isBlank(parts) || readingScan)
                        .fontWeight(.semibold)
                }
            }
        }
        .onAppear(perform: prepare)
        .onChange(of: text) { _, _ in keepDraft() }
        .onChange(of: title) { _, _ in keepDraft() }
        .onChange(of: audience) { _, _ in keepDraft() }
        .onChange(of: phase) { _, now in
            if now != .active, prepared, !finished, !draftLocked, !isLegacy, hasChanges {
                store.storeDraft(
                    draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "",
                    mustSeal: mustSeal, createdAt: chosenDate
                )
            }
            // A photographed page never shows in the app switcher or behind the lock.
            if now != .active { closeScanScreens() }
        }
        .onChange(of: audience) { _, now in
            if now == .private, store.privateUnlocked || !mustSeal { epoch = store.lockEpoch }
        }
        .onChange(of: store.lockEpoch) { _, _ in bodyFocused = false }
        .onChange(of: store.privateUnlocked) { _, unlocked in
            guard unlocked else { return }
            epoch = store.lockEpoch
            if draftLocked { restoreDraft(merging: true) }
        }
        .privacyCover(showsPrivate: showsPrivate, openedAtEpoch: epoch, close: closeFromCover)
        .onChange(of: store.appLocked) { _, locked in
            if locked {
                confirmDiscard = false
                confirmCloseNoKey = false
                closeScanScreens()
            }
        }
        .alert(Copy.Write.cameraDenied, isPresented: $cameraDenied) {
            Button(Copy.Write.openSettings) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button(Copy.Write.cancel, role: .cancel) {}
        }
        .confirmationDialog(Copy.Write.closeLockedNoKey, isPresented: $confirmCloseNoKey, titleVisibility: .visible) {
            Button(Copy.Write.closeAnyway, role: .destructive) { finish() }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
        .interactiveDismissDisabled(hasChanges && !Note.isBlank(parts))
        .confirmationDialog(
            editing == nil ? Copy.Write.discardNote : Copy.Write.discardChanges,
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button(Copy.Write.discard, role: .destructive) {
                discardUnsaved()
            }
            Button(Copy.Write.keepWriting, role: .cancel) {}
        }
        .sheet(isPresented: $pickingDate) { dateSheet }
        .confirmationDialog(Copy.Write.scanPage, isPresented: $scanChoice, titleVisibility: .visible) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button(Copy.Write.scanCamera) { openCamera() }
            }
            Button(Copy.Write.scanPhotos) { photoPick = true }
            Button(Copy.Write.cancel, role: .cancel) {}
        }
        .photosPicker(isPresented: $photoPick, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            Task { await loadPhoto(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onImage: { image in
                    showCamera = false
                    cropImage = image
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: Binding(get: { cropImage != nil }, set: { if !$0 { cropImage = nil } })) {
            if let cropImage {
                CropScanView(
                    image: cropImage,
                    onCancel: { self.cropImage = nil },
                    onRead: { cropped in
                        self.cropImage = nil
                        Task { await readScan(cropped) }
                    }
                )
            }
        }
        .accessibilityIdentifier("write-sheet")
    }

    private var dateAndScan: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                dateButton
                Spacer(minLength: 8)
                scanButton
            }
            VStack(alignment: .leading, spacing: 4) {
                dateButton
                scanButton
            }
        }
    }

    private var dateButton: some View {
        Button {
            pickedDay = createdAt
            pickingDate = true
        } label: {
            HStack(spacing: 4) {
                Text(compactPageDate)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .font(Theme.label)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: true, vertical: false)
            .frame(minHeight: Theme.minTarget)
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityLabel(Copy.Write.dateWritten)
        .accessibilityValue(pageDate)
        .layoutPriority(1)
    }

    @ViewBuilder private var scanButton: some View {
        if editing == nil, !isLegacy {
            Button {
                scanChoice = true
            } label: {
                Label(scannedOnce ? Copy.Write.scanAgain : Copy.Write.scanPage, systemImage: "doc.viewfinder")
                    .font(Theme.label.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .frame(minHeight: Theme.minTarget)
            }
            .buttonStyle(InkButtonStyle())
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            if title.isEmpty {
                Text(Copy.Write.titleOffer).font(Theme.label).foregroundStyle(Theme.muted)
            }
            TextField(Copy.Write.titlePlaceholder, text: $title)
                .font(Theme.title)
                .foregroundStyle(Theme.ink)
                .frame(minHeight: Theme.minTarget)
                .writingToolsBehavior(.disabled)
                .accessibilityLabel(Copy.Write.titlePlaceholder)
            Rule()
        }
    }

    private var dateSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                DatePicker(
                    Copy.Write.dateWritten,
                    selection: $pickedDay,
                    in: Self.earliestDate...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(Theme.accent)
                Text(Copy.Write.dateHint)
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                Spacer()
            }
            .pagePadding()
            .padding(.top, 12)
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(Copy.Write.dateWritten)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Write.done) {
                        // Only a different day changes the date: a note keeps its exact time otherwise, and a note
                        // moved to another day is filed at noon on that day, never later than now.
                        if !Calendar.current.isDate(pickedDay, inSameDayAs: createdAt) {
                            createdAt = Calendar.current.isDate(pickedDay, inSameDayAs: startDate)
                                ? startDate
                                : Note.noonCreationDate(on: pickedDay)
                        }
                        pickingDate = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// 1 January 1900: the earliest date a note can be filed under.
    static let earliestDate: Date = Note.earliestCreationDate

    /// Opens the camera, or explains how to allow it when the camera was refused.
    private func openCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { showCamera = true } else { cameraDenied = true }
                }
            }
        default:
            cameraDenied = true
        }
    }

    /// Closes the camera, the photo picker, the crop screen and the date sheet, and lets go of the photo.
    private func closeScanScreens() {
        showCamera = false
        photoPick = false
        scanChoice = false
        pickingDate = false
        cropImage = nil
        photoItem = nil
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
            cropImage = image
        }
        photoItem = nil
    }

    private func readScan(_ image: UIImage) async {
        readingScan = true
        scanError = nil
        let recognized = await PageOCR.recognize(image)
        readingScan = false
        guard let recognized else {
            scanError = Copy.Write.scanFailed
            return
        }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            text = recognized
        } else {
            text += "\n\n" + recognized
        }
        scannedOnce = true
        scanNotice = true
    }

    private func cancel() {
        if hasChanges && !Note.isBlank(parts) {
            confirmDiscard = true
        } else {
            if !draftLocked { store.clearDraft(draftKey) }
            finish()
        }
    }

    /// Keeps the confirmation, then holds the unsaved draft so Undo discard can bring it back.
    private func discardUnsaved() {
        if !draftLocked, !isLegacy, editing == nil {
            store.holdDiscardedDraft(
                key: draftKey,
                audience: effectiveAudience,
                text: text,
                title: showsTitle ? title : "",
                createdAt: createdAt,
                mustSeal: mustSeal
            )
            store.clearDraft(draftKey)
        } else if !draftLocked {
            store.clearDraft(draftKey)
        }
        finish()
    }

    private func finish() {
        finished = true
        dismiss()
    }

    private func closeFromCover() {
        let unsaved = hasChanges && !Note.isBlank(parts)
        if !draftLocked && !isLegacy && store.canSealDrafts {
            if unsaved {
                store.storeDraft(
                    draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "",
                    mustSeal: true, createdAt: chosenDate
                )
            }
            finish()
        } else if unsaved {
            confirmCloseNoKey = true
        } else {
            finish()
        }
    }

    private func keepDraft() {
        guard prepared, !finished, !draftLocked, !isLegacy else { return }
        if !hasChanges {
            store.clearDraft(draftKey)
            return
        }
        store.keepDraft(
            draftKey, audience: effectiveAudience, text: text, title: showsTitle ? title : "",
            mustSeal: mustSeal, createdAt: chosenDate
        )
    }

    private func prepare() {
        guard !prepared else { return }
        store.clearSaveError()
        epoch = store.lockEpoch
        if let editing {
            guard let existing = store.parts(of: editing) else {
                dismiss()
                return
            }
            audience = editing.audience
            title = store.title(of: editing) ?? ""
            createdAt = editing.createdAt
            if existing.count == 1, existing[0].label == nil {
                text = existing[0].text
            } else {
                legacyParts = existing
            }
        } else {
            createdAt = Date()
        }
        startText = text
        startTitle = title
        startAudience = audience
        startDate = createdAt
        restoreDraft()
        // Writing brought back by Undo discard comes straight from memory, with its chosen date.
        if let held = store.takeRestoredDraft(for: draftKey) {
            draftLocked = false
            text = held.text ?? ""
            title = held.title ?? ""
            if !isAnswerToPrivate { audience = held.audience }
            if let date = held.createdAt { createdAt = date }
        }
        prepared = true
        if editing == nil && !draftLocked { bodyFocused = true }
    }

    private func restoreDraft(merging: Bool = false) {
        guard !isLegacy else { return }
        switch store.draft(draftKey) {
        case .none:
            draftLocked = false
        case .locked:
            draftLocked = true
        case let .ready(savedAudience, savedText, savedTitle):
            let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            draftLocked = false
            if merging && !typed.isEmpty && typed != startText.trimmingCharacters(in: .whitespacesAndNewlines) {
                text = savedText + "\n\n" + text
                if !isAnswerToPrivate { audience = .private }
            } else {
                text = savedText
                if !isAnswerToPrivate { audience = savedAudience }
                if !savedTitle.isEmpty { title = savedTitle }
                if let date = store.draftDate(draftKey) { createdAt = date }
            }
            if merging && title.isEmpty { title = savedTitle }
        }
    }

    private func save() {
        let saved: Bool
        let chosenTitle = showsTitle ? title : nil
        if let editing {
            saved = store.update(editing.id, audience: audience, parts: parts, title: chosenTitle)
            // The date changes only when the writer moved the note to another day.
            if saved, dayChanged { store.setCreatedAt(editing.id, to: Note.clampedCreationDate(createdAt)) }
        } else {
            // A new note on today's date is filed at the moment it is saved; a backdated one at its chosen date.
            let filed = dayChanged ? Note.clampedCreationDate(createdAt) : Note.wholeSecond(Date())
            saved = store.add(audience: audience, parts: parts, title: chosenTitle, at: filed)
        }
        if saved {
            if !draftLocked || editing != nil { store.clearDraft(draftKey) }
            Haptics.saved()
            finish()
        }
    }
}

/// For my children or Only me, as a clear switch. Only me uses a cool slate tint and a lock.
struct AudiencePicker: View {
    @Binding var audience: Audience

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                option(Copy.Write.forThem, .forThem, lock: false)
                option(Copy.Write.privateLabel, .private, lock: true)
            }
            .padding(4)
            .background(audience == .private ? Theme.slate : Theme.paper, in: Capsule())
            .overlay(Capsule().stroke(Theme.rule, lineWidth: 1))
        }
        .sensoryFeedback(.selection, trigger: audience)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Write.audienceLabel)
    }

    private func option(_ title: String, _ value: Audience, lock: Bool) -> some View {
        Button { audience = value } label: {
            HStack(spacing: 6) {
                if lock {
                    Image(systemName: audience == .private ? "lock.fill" : "lock")
                        .font(.footnote)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.system(.body).weight(audience == value ? .semibold : .medium))
            }
            .foregroundStyle(audience == value ? Theme.ink : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
            .background(audience == value ? Theme.ground : Color.clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(InkButtonStyle())
        .accessibilityAddTraits(audience == value ? [.isSelected] : [])
    }
}

/// What the chosen audience means, in one line.
struct AudienceHint: View {
    let audience: Audience
    var body: some View {
        Text(audience == .forThem ? Copy.Write.forThemHint : Copy.Write.privateHint)
            .font(.footnote)
            .foregroundStyle(Theme.muted)
    }
}

/// Cancel and Save as words, kept for the answer sheet.
struct WritingActions: View {
    let saveTitle: String
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                WordButton(title: Copy.Write.cancel, action: cancel)
                Spacer()
                WordButton(title: saveTitle, prominent: true, action: save).disabled(!canSave)
            }
            VStack(alignment: .leading, spacing: 0) {
                WordButton(title: saveTitle, prominent: true, action: save).disabled(!canSave)
                WordButton(title: Copy.Write.cancel, action: cancel)
            }
        }
    }
}

enum Haptics {
    /// A soft tap on save: the moment is quiet, not a celebration.
    @MainActor static func saved() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
}
