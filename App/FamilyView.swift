import SwiftUI

/// The one page on how the family gets the notes, and whether the last copy worked.
struct FamilyView: View {
    @Environment(NotebookStore.self) private var store
    @State private var name = ""
    @State private var copying = false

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
                Text(Copy.Family.lead).font(Theme.reading).foregroundStyle(Theme.ink)

                FamilySection(heading: Copy.Family.statusHeading) {
                    Text(status)
                        .foregroundStyle(statusIsProblem ? Theme.accent : Theme.ink)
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
                    if let folder = store.notebook.familyFolderName {
                        Text(Copy.Family.folderName(folder)).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                }
                FamilySection(heading: Copy.Family.whereHeading) {
                    Text(store.lastExport?.place == .onThisPhone ? Copy.Family.whereBodyLocal : Copy.Family.whereBody)
                }
                FamilySection(heading: Copy.Family.legacyHeading) { Text(Copy.Family.legacyBody) }
                FamilySection(heading: Copy.Family.privateHeading) { Text(Copy.Family.privateBody) }
                FamilySection(heading: Copy.Family.printHeading) { Text(Copy.Family.printBody) }
                FamilySection(heading: Copy.Family.nameLabel) {
                    TextField(Copy.Welcome.namePlaceholder, text: $name)
                        .font(Theme.writing)
                        .padding(12)
                        .frame(minHeight: Theme.minTarget)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.rule))
                        .onSubmit { store.setFamilyName(name) }
                        .accessibilityLabel(Copy.Family.nameLabel)
                }
            }
            .padding(Theme.pad)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle(Copy.Family.title)
        .onAppear { name = store.notebook.familyName ?? "" }
        .onDisappear {
            if name != (store.notebook.familyName ?? "") { store.setFamilyName(name) }
        }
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
