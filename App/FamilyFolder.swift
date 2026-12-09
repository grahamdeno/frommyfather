import Foundation
import KeptCore

/// Where the family copy is written.
///
/// First choice: the app's folder in iCloud Drive ("Kept" in the Files app), which a Legacy Contact can reach.
/// If iCloud Drive is off, the copy goes to the app's own folder on the phone (Files: On My iPhone > Kept) and the
/// For your family page says so plainly.
///
/// Safety rules:
/// - A hidden marker file names the notebook that owns the folder. Kept never writes into, or removes files from, a
///   folder owned by another notebook (for example after a reinstall or on a new phone without a restore), so an
///   earlier family copy can't be erased by a fresh start.
/// - Only Kept's own year files ("Kept 2026.txt") are ever removed, and only when this notebook no longer has a
///   For them note for that year.
/// - After a successful copy to iCloud Drive, the older copy on the phone is cleared, so text later made Private
///   doesn't linger there.
enum FamilyFolder {
    static let containerID = "iCloud.com.grahamdeno.kept"
    static let markerName = ".kept-notebook"

    enum Place: String, Codable {
        case iCloudDrive
        case onThisPhone
    }

    enum Problem: String, Codable {
        case otherNotebook
        case writeFailed
    }

    struct Result: Codable, Equatable {
        var date: Date
        var place: Place
        var fileCount: Int
        var problem: Problem?
        var error: String?
    }

    /// "Kept 2026.txt" and the like: the only files the copy may remove.
    static func isYearFile(_ name: String) -> Bool {
        name.range(of: #"^Kept \d{4}\.txt$"#, options: .regularExpression) != nil
    }

    static var localFolder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Writes every file. Call off the main thread (through `FamilyCopier`): the iCloud lookup can block.
    static func write(_ files: [String: String], notebookID: UUID) -> Result {
        let fm = FileManager.default
        if let ubiquity = fm.url(forUbiquityContainerIdentifier: containerID) {
            let folder = ubiquity.appendingPathComponent("Documents", isDirectory: true)
            let result = write(files, notebookID: notebookID, to: folder, place: .iCloudDrive, coordinated: true)
            if result.problem == nil {
                clearLocalCopy(notebookID: notebookID)
            }
            return result
        }
        return write(files, notebookID: notebookID, to: localFolder, place: .onThisPhone, coordinated: false)
    }

    static func write(_ files: [String: String], notebookID: UUID, to folder: URL, place: Place, coordinated: Bool) -> Result {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            switch owner(of: folder) {
            case .some(let id) where id != notebookID:
                return Result(date: Date(), place: place, fileCount: 0, problem: .otherNotebook, error: nil)
            case .none where hasYearFiles(folder):
                // Year files with no marker were left by another notebook.
                return Result(date: Date(), place: place, fileCount: 0, problem: .otherNotebook, error: nil)
            default:
                break
            }
            try put(Data(notebookID.uuidString.utf8), at: folder.appendingPathComponent(markerName), coordinated: coordinated)
            for (name, contents) in files {
                try put(Data(contents.utf8), at: folder.appendingPathComponent(name), coordinated: coordinated)
            }
            for name in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where isYearFile(name) && files[name] == nil {
                try remove(folder.appendingPathComponent(name), coordinated: coordinated)
            }
            return Result(date: Date(), place: place, fileCount: files.count, problem: nil, error: nil)
        } catch {
            return Result(date: Date(), place: place, fileCount: 0, problem: .writeFailed, error: error.localizedDescription)
        }
    }

    static func owner(of folder: URL) -> UUID? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(markerName)),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return UUID(uuidString: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func hasYearFiles(_ folder: URL) -> Bool {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).contains(where: isYearFile)
    }

    /// Removes this notebook's year files and marker from the phone-only folder. Leaves anything else alone.
    static func clearLocalCopy(notebookID: UUID) {
        let folder = localFolder
        guard owner(of: folder) == notebookID else { return }
        let fm = FileManager.default
        for name in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where isYearFile(name) || name == FamilyExport.readmeFileName {
            try? fm.removeItem(at: folder.appendingPathComponent(name))
        }
        try? fm.removeItem(at: folder.appendingPathComponent(markerName))
    }

    private static func put(_ data: Data, at url: URL, coordinated: Bool) throws {
        guard coordinated else {
            try data.write(to: url, options: [.atomic])
            return
        }
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { target in
            do { try data.write(to: target, options: [.atomic]) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }

    private static func remove(_ url: URL, coordinated: Bool) throws {
        guard coordinated else {
            try FileManager.default.removeItem(at: url)
            return
        }
        var coordinationError: NSError?
        var removeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &coordinationError) { target in
            do { try FileManager.default.removeItem(at: target) } catch { removeError = error }
        }
        if let error = coordinationError ?? removeError { throw error }
    }
}

/// Runs family copies one at a time, in the order they were asked for, off the main thread.
actor FamilyCopier {
    func write(_ files: [String: String], notebookID: UUID) -> FamilyFolder.Result {
        FamilyFolder.write(files, notebookID: notebookID)
    }
}
