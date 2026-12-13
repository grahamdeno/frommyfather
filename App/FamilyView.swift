import NotebookCore
import QuickLook
import SwiftUI

/// The one page on how the family gets the notes, and whether the last copy worked.
struct FamilyView: View {
    @Environment(NotebookStore.self) private var store
    @State private var name = ""
    @State private var copying = false
    @State private var previewURL: URL?
    @State private var previewURLs: [URL] = []
    @Environment(\.scenePhase) private var phase

    private var status: String {
        guard let last = store.lastExport else { return Copy.Family.never }
        let when = Dates.whenCopied(last.date)
        switch last.problem {
        case .otherNotebook: return Copy.Family.otherNotebook
        case .checking: return Copy.Family.checking
        case .writeFailed: return Copy.Family.failed(when)
        case nil: break
        }
        switch last.place {
        case .iCloudDrive: return Copy.Family.copied(when)
        case .onThisPhone: return Copy.Family.copiedLocal(when)
        }
    }

    private var statusIsProblem: Bool {
        guard let last = store.lastExport else { return true }
        return last.problem != nil || last.place == .onThisPhone
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PlaceHeading(text: Copy.Family.title)
                Text(Copy.Family.lead).font(Theme.reading).foregroundStyle(Theme.ink)

                // Until the person marks it done, the one step outside the app comes first.
                if !store.legacyContactAdded { legacySection }

                FamilySection(heading: Copy.Family.statusHeading) {
                    if statusIsProblem {
                        ProblemText(message: status)
                    } else {
                        Text(status)
                    }
                    ActionRow {
                        WordButton(title: Copy.Family.saveNow) {
                            copying = true
                            Task {
                                await store.exportNow()
                                copying = false
                            }
                        }
                        .disabled(copying)
                        WordButton(title: Copy.Family.preview, prominent: true, action: openPreview)
                            .accessibilityHint(Copy.Family.previewHint)
                    }
                    if store.lastExport?.problem == .otherNotebook || store.lastExport?.problem == .checking {
                        WordButton(title: Copy.Family.keepBoth, prominent: true) {
                            copying = true
                            Task {
                                await store.keepBothFolders()
                                copying = false
                            }
                        }
                        .disabled(copying)
                        Text(Copy.Family.keepBothHint).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                    if let folder = store.notebook.familyFolderName {
                        Text(Copy.Family.folderName(folder)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                }
                FamilySection(heading: Copy.Family.whereHeading) {
                    Text(store.lastExport?.place == .onThisPhone ? Copy.Family.whereBodyLocal : Copy.Family.whereBody)
                }
                if store.legacyContactAdded { legacySection }
                FamilySection(heading: Copy.AppLock.heading) { AppLockChoice(offer: false) }
                FamilySection(heading: Copy.Family.privateHeading) { Text(Copy.Family.privateBody) }
                FamilySection(heading: Copy.Family.printHeading) { Text(Copy.Family.printBody) }
                FamilySection(heading: Copy.Family.nameLabel) {
                    UnderlinedField(placeholder: Copy.Welcome.namePlaceholder, text: $name, accessibilityLabel: Copy.Family.nameLabel)
                        .onSubmit { saveName() }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Family.title)
        .toolbar(.hidden, for: .navigationBar)
        .quickLookPreview($previewURL, in: previewURLs)
        .onAppear {
            name = store.notebook.familyName ?? ""
            removePreviewFiles()
        }
        // The three places stay alive, so the name is saved a moment after typing stops, not on leaving the page.
        .task(id: name) {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            saveName()
        }
        .onChange(of: phase) { _, now in
            guard now != .active else { return }
            saveName()
            // With the lock on, the preview closes before iOS takes the app switcher picture.
            if store.appLockEnabled, previewURL != nil {
                previewURL = nil
                removePreviewFiles()
            }
        }
        // The system preview sits above every cover, so it closes when the app lock comes up.
        .onChange(of: store.appLocked) { _, locked in
            if locked {
                previewURL = nil
                removePreviewFiles()
            }
        }
        .onDisappear { saveName() }
        .onChange(of: previewURL) { _, url in
            if url == nil { removePreviewFiles() }
        }
    }

    private func saveName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != (store.notebook.familyName ?? "") else { return }
        store.setFamilyName(trimmed)
    }

    private var legacySection: some View {
        FamilySection(heading: store.legacyContactAdded ? Copy.Family.legacyDoneHeading : Copy.Family.legacyHeading) {
            Text(Copy.Family.legacyBody)
            if store.legacyContactAdded {
                Text(Copy.Family.legacyDone).font(Theme.label).foregroundStyle(Theme.muted)
                WordButton(title: Copy.Family.legacyUndo) { store.setLegacyContactAdded(false) }
            } else {
                WordButton(title: Copy.Family.legacyMarkDone, prominent: true) { store.setLegacyContactAdded(true) }
            }
        }
    }

    /// Writes the Read this first file and this year's notes, exactly as the family copy holds them, to a temporary
    /// folder and opens them in the system preview. Only For them notes are in these files, as in the family copy.
    private func openPreview() {
        removePreviewFiles()
        let files = FamilyExport.files(for: store.notebook)
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        var names = [FamilyExport.readmeFileName]
        if files["Notes \(year).txt"] != nil {
            names.append("Notes \(year).txt")
        } else if let latest = files.keys.filter({ $0 != FamilyExport.readmeFileName }).sorted().last {
            names.append(latest)
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("FamilyPreview", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var urls: [URL] = []
        for name in names {
            guard let text = files[name] else { continue }
            let url = folder.appendingPathComponent(name)
            if (try? Data(text.utf8).write(to: url, options: .atomic)) != nil { urls.append(url) }
        }
        previewURLs = urls
        previewURL = urls.first
    }

    private func removePreviewFiles() {
        try? FileManager.default.removeItem(at: FileManager.default.temporaryDirectory.appendingPathComponent("FamilyPreview"))
        previewURLs = []
    }

    private struct FamilySection<Content: View>: View {
        let heading: String
        @ViewBuilder let content: Content

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                Text(heading).font(Theme.action).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                content.font(.body).foregroundStyle(Theme.ink)
            }
        }
    }
}

/// The app lock setting, as plain words. On Welcome it is offered once; on Family it explains itself.
struct AppLockChoice: View {
    @Environment(NotebookStore.self) private var store
    let offer: Bool
    @State private var working = false

    var body: some View {
        let method = store.unlockMethodName
        VStack(alignment: .leading, spacing: 8) {
            Text(offer ? Copy.AppLock.welcomeOffer(method) : Copy.AppLock.body(method))
                .font(offer ? Theme.label : .body)
                .foregroundStyle(offer ? Theme.muted : Theme.ink)
            if store.appLockEnabled {
                Text(Copy.AppLock.isOn).font(Theme.label).foregroundStyle(Theme.muted)
                WordButton(title: Copy.AppLock.turnOff) { change(false) }.disabled(working)
            } else {
                WordButton(title: Copy.AppLock.turnOn(method)) { change(true) }.disabled(working)
            }
            if let message = store.appLockMessage {
                ProblemText(message: message, font: Theme.label)
            }
        }
    }

    private func change(_ on: Bool) {
        working = true
        Task {
            await store.setAppLock(on)
            working = false
        }
    }
}
