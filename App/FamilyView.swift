import NotebookCore
import QuickLook
import SwiftUI

/// How the notes reach the family, and whether that is set up.
struct FamilyView: View {
    @Environment(NotebookStore.self) private var store
    @State private var copying = false
    @State private var previewURL: URL?
    @State private var previewURLs: [URL] = []
    @State private var choosingBook = false
    @State private var settingsOpen = false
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
            VStack(alignment: .leading, spacing: 20) {
                PlaceHeading(text: Copy.Family.title)
                statusCard
                if !store.legacyContactAdded { legacyCard }
                disclosure(Copy.Family.whereHeading, systemImage: "folder") {
                    Text(store.lastExport?.place == .onThisPhone ? Copy.Family.whereBodyLocal : Copy.Family.whereBody)
                    if let folder = store.notebook.familyFolderName {
                        Text(Copy.Family.folderName(folder)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                    WordButton(title: Copy.Family.saveNow) {
                        copying = true
                        Task {
                            await store.exportNow()
                            copying = false
                        }
                    }
                    .disabled(copying)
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
                }
                disclosure(Copy.Family.privateHeading, systemImage: "lock") {
                    Text(Copy.Family.privateBody)
                    Text(Copy.Family.printBody)
                }
                if store.legacyContactAdded { legacyCard }
            }
            .readingColumn()
            .pagePadding()
            .padding(.bottom, Theme.tabClearance)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Family.title)
        .navigationBarTitleDisplayMode(.inline)
        .settingsToolbar(isPresented: $settingsOpen)
        .quickLookPreview($previewURL, in: previewURLs)
        .onAppear { removePreviewFiles() }
        .confirmationDialog(Copy.Family.printBook, isPresented: $choosingBook, titleVisibility: .visible) {
            Button(Copy.Family.printChoice) { makeBook(printing: true) }
            Button(Copy.Family.savePDFChoice) { makeBook(printing: false) }
            Button(Copy.Write.cancel, role: .cancel) {}
        }
        // Settings and the yearly check-in ask Family to open the preview itself.
        .onChange(of: store.familyPreviewRequested, initial: true) { _, requested in
            if requested {
                store.familyPreviewRequested = false
                // Wait for the Settings sheet to finish closing before the preview opens.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { openPreview() }
            }
        }
        .onChange(of: phase) { _, now in
            guard now != .active else { return }
            if store.appLockEnabled, previewURL != nil {
                previewURL = nil
                removePreviewFiles()
            }
        }
        .onChange(of: store.appLocked) { _, locked in
            if locked {
                previewURL = nil
                choosingBook = false
                removePreviewFiles()
            }
        }
        .onChange(of: previewURL) { _, url in
            if url == nil { removePreviewFiles() }
        }
        .accessibilityIdentifier("family-screen")
    }

    private var statusCard: some View {
        PaperCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.Family.statusCard)
                    .font(Theme.label.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .textCase(.uppercase)
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: statusIsProblem ? "exclamationmark.circle" : "checkmark.circle.fill")
                        .foregroundStyle(Theme.ink)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.lastExport?.place == .iCloudDrive && store.lastExport?.problem == nil
                             ? Copy.Family.syncedToiCloud
                             : (store.lastExport?.place == .onThisPhone ? Copy.Family.syncedLocal : Copy.Family.statusHeading))
                            .font(Theme.action)
                            .foregroundStyle(Theme.ink)
                        Text(Copy.Family.synced(store.forThemCount))
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                    }
                }
                if statusIsProblem {
                    ProblemText(message: status, font: Theme.label)
                }
                SoftButton(title: Copy.Family.preview, action: openPreview)
                    .accessibilityHint(Copy.Family.previewHint)
                FilledButton(title: Copy.Family.printBook, systemImage: "printer") { choosingBook = true }
                    .accessibilityHint(Copy.Family.printBookHint)
                BackupButton()
            }
        }
    }

    private var legacyCard: some View {
        PaperCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(store.legacyContactAdded ? Copy.Family.legacyDoneHeading : Copy.Family.legacyHeading)
                        .font(Theme.action)
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !store.legacyContactAdded {
                        Text(Copy.Family.notYet)
                            .font(Theme.label)
                            .foregroundStyle(Theme.muted)
                    }
                }
                numbered(1, Copy.Family.legacyStep1)
                numbered(2, Copy.Family.legacyStep2)
                numbered(3, Copy.Family.legacyStep3)
                Text(Copy.Family.legacyBody)
                    .font(Theme.label)
                    .foregroundStyle(Theme.muted)
                if store.legacyContactAdded {
                    Text(Copy.Family.legacyDone).font(Theme.label).foregroundStyle(Theme.muted)
                    WordButton(title: Copy.Family.legacyUndo) { store.setLegacyContactAdded(false) }
                } else {
                    WordButton(title: Copy.Family.legacyMarkDone, prominent: true) { store.setLegacyContactAdded(true) }
                }
            }
        }
    }

    private func numbered(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(Theme.action)
                .foregroundStyle(Theme.accent)
                .frame(width: 22, alignment: .leading)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.ink)
        }
    }

    private func disclosure<Content: View>(_ title: String, systemImage: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
            .padding(.top, 8)
            .font(.body)
            .foregroundStyle(Theme.ink)
        } label: {
            Label(title, systemImage: systemImage)
                .font(Theme.action)
                .foregroundStyle(Theme.ink)
                .frame(minHeight: Theme.minTarget, alignment: .leading)
        }
        .padding(14)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func openPreview() {
        removePreviewFiles()
        let files = FamilyExport.files(for: store.notebookForExport)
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

    private func makeBook(printing: Bool) {
        guard let url = BookPDF.writeTemporary(notebook: store.notebookForExport) else { return }
        // Start once the confirmation dialog has finished closing, so the sheet has a screen to appear on.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            if printing { BookPrint.print(url: url) } else { BookPrint.share(url) }
        }
    }

    private func removePreviewFiles() {
        try? FileManager.default.removeItem(at: FileManager.default.temporaryDirectory.appendingPathComponent("FamilyPreview"))
        previewURLs = []
    }
}

/// The app lock offer, as plain words. Shown once after the first saved note. Settings uses a toggle.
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
