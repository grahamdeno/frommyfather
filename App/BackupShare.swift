import NotebookCore
import SwiftUI
import UIKit

/// Builds the dated backup ZIP on the phone and opens the share sheet. Private notes never enter it.
enum BackupShare {
    @MainActor
    static func makeZip(notebook: Notebook) -> URL? {
        var files: [String: Data] = [:]
        for (name, text) in BackupArchive.textFiles(for: notebook) {
            files[name] = Data(text.utf8)
        }
        files[BackupArchive.bookletFileName] = BookPDF.make(notebook: notebook)
        let zip = BackupArchive.zip(files: files)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(BackupArchive.fileName(on: Date()))
        do {
            try zip.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    @MainActor
    static func present(notebook: Notebook) -> Bool {
        guard let url = makeZip(notebook: notebook) else { return false }
        BookPrint.share(url)
        return true
    }
}

/// Save Backup ZIP as a plain word, used on Family and in Settings.
struct BackupButton: View {
    @Environment(NotebookStore.self) private var store
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SoftButton(title: Copy.Settings.saveBackup, systemImage: "archivebox") {
                failed = !BackupShare.present(notebook: store.notebookForExport)
            }
            .accessibilityHint(Copy.Family.saveBackupHint)
            if failed {
                ProblemText(message: Copy.Settings.backupFailed, font: Theme.label)
            }
        }
    }
}
