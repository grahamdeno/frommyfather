import Foundation
import NotebookCore

/// Where the family copy is written.
///
/// First choice: the app's folder in iCloud Drive ("From My Father" in the Files app), which a Legacy Contact can reach.
/// If iCloud Drive is off, the copy goes to the app's own folder on the phone (Files: On My iPhone > From My Father) and the
/// For your family page says so plainly.
///
/// Safety rules (decided in NotebookCore's `FolderOwnership`, which is tested):
/// - A hidden marker names the notebook that owns the folder. From My Father never writes into, or removes files from, a
///   folder owned by another notebook, so an earlier family copy can't be erased by a fresh start.
/// - An unmarked iCloud folder is claimed only after iCloud has listed its contents this launch.
/// - Only From My Father's own year files are ever removed, and only when this notebook has no For them note for that year.
/// - After a successful copy to iCloud Drive, this notebook's older copy on the phone is cleared.
enum FamilyFolder {
    static let containerID = "iCloud.com.grahamdeno.frommyfather"

    enum Place: String, Codable {
        case iCloudDrive
        case onThisPhone
    }

    enum Problem: String, Codable {
        case otherNotebook
        case checking
        case writeFailed
    }

    struct Result: Codable, Equatable {
        var date: Date
        var place: Place
        var fileCount: Int
        var problem: Problem?
        var error: String?
    }

    static var localRoot: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func folder(in root: URL, subfolder: String?) -> URL {
        guard let subfolder, !subfolder.isEmpty else { return root }
        return root.appendingPathComponent(subfolder, isDirectory: true)
    }

    /// Writes every file. Call off the main thread (through `FamilyCopier`): the iCloud lookup can block.
    /// - Parameter iCloudNames: names iCloud listed in the target folder this launch, or nil if it has not listed it.
    static func write(_ files: [String: String], notebookID: UUID, subfolder: String?, iCloudNames: Set<String>?) -> Result {
        let fm = FileManager.default
        if let ubiquity = fm.url(forUbiquityContainerIdentifier: containerID) {
            let root = ubiquity.appendingPathComponent("Documents", isDirectory: true)
            let target = folder(in: root, subfolder: subfolder)
            let result = write(files, notebookID: notebookID, to: target, place: .iCloudDrive, iCloudNames: iCloudNames)
            if result.problem == nil {
                clearLocalCopy(notebookID: notebookID, subfolder: subfolder)
            }
            return result
        }
        let target = folder(in: localRoot, subfolder: subfolder)
        return write(files, notebookID: notebookID, to: target, place: .onThisPhone, iCloudNames: nil)
    }

    private static func write(_ files: [String: String], notebookID: UUID, to folder: URL, place: Place, iCloudNames: Set<String>?) -> Result {
        let fm = FileManager.default
        let coordinated = place == .iCloudDrive
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let local = Set((try? fm.contentsOfDirectory(atPath: folder.path)) ?? [])
            // On the phone the local listing is complete. In iCloud Drive it is complete only with iCloud's listing.
            let names: Set<String>? = place == .onThisPhone ? local : iCloudNames.map { $0.union(local) }
            let markerURL = folder.appendingPathComponent(FolderOwnership.markerName)
            switch FolderOwnership.decide(me: notebookID, markerOwner: owner(of: folder), names: names) {
            case .otherNotebook:
                return Result(date: Date(), place: place, fileCount: 0, problem: .otherNotebook, error: nil)
            case .checking:
                if coordinated { try? fm.startDownloadingUbiquitousItem(at: markerURL) }
                return Result(date: Date(), place: place, fileCount: 0, problem: .checking, error: nil)
            case .write:
                break
            }
            try put(Data(notebookID.uuidString.utf8), at: markerURL, coordinated: coordinated)
            for (name, contents) in files {
                try put(Data(contents.utf8), at: folder.appendingPathComponent(name), coordinated: coordinated)
            }
            for name in local where FolderOwnership.isYearFile(name) && files[FolderOwnership.realName(name)] == nil {
                try remove(folder.appendingPathComponent(name), coordinated: coordinated)
            }
            return Result(date: Date(), place: place, fileCount: files.count, problem: nil, error: nil)
        } catch {
            return Result(date: Date(), place: place, fileCount: 0, problem: .writeFailed, error: error.localizedDescription)
        }
    }

    static func owner(of folder: URL) -> UUID? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(FolderOwnership.markerName)),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return UUID(uuidString: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Removes this notebook's year files, readme and marker from the phone-only folder. Leaves anything else alone.
    static func clearLocalCopy(notebookID: UUID, subfolder: String?) {
        let target = folder(in: localRoot, subfolder: subfolder)
        guard owner(of: target) == notebookID else { return }
        let fm = FileManager.default
        for name in (try? fm.contentsOfDirectory(atPath: target.path)) ?? []
        where FolderOwnership.isYearFile(name) || name == FamilyExport.readmeFileName {
            try? fm.removeItem(at: target.appendingPathComponent(name))
        }
        try? fm.removeItem(at: target.appendingPathComponent(FolderOwnership.markerName))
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
        if let coordinationError { throw coordinationError }
        if let writeError { throw writeError }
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
        if let coordinationError { throw coordinationError }
        if let removeError { throw removeError }
    }
}

/// Runs family copies off the main thread.
actor FamilyCopier {
    /// Opens the iCloud container. Returns false when iCloud Drive is off.
    func openContainer() -> Bool {
        FileManager.default.url(forUbiquityContainerIdentifier: FamilyFolder.containerID) != nil
    }

    func write(_ files: [String: String], notebookID: UUID, subfolder: String?, iCloudNames: Set<String>?) -> FamilyFolder.Result {
        FamilyFolder.write(files, notebookID: notebookID, subfolder: subfolder, iCloudNames: iCloudNames)
    }
}

/// Asks iCloud for the names of the files in the family folder, including ones not yet downloaded to this phone.
/// Returns nil if iCloud Drive is off or the listing doesn't arrive in time.
@MainActor
enum ICloudListing {
    static func names(in subfolder: String?, timeout: Duration = .seconds(20)) async -> Set<String>? {
        guard FileManager.default.ubiquityIdentityToken != nil else { return nil }
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K LIKE '*'", NSMetadataItemFSNameKey)

        let gathered: Bool = await withCheckedContinuation { continuation in
            let gate = OnceGate(continuation)
            let observer = NotificationCenter.default.addObserver(
                forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main
            ) { _ in
                gate.finish(true)
            }
            gate.onFinish = { NotificationCenter.default.removeObserver(observer) }
            guard query.start() else {
                gate.finish(false)
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: timeout)
                gate.finish(false)
            }
        }
        query.disableUpdates()
        defer { query.stop() }
        guard gathered else { return nil }

        let expectedParent = (subfolder?.isEmpty == false) ? subfolder! : "Documents"
        var names = Set<String>()
        for case let item as NSMetadataItem in query.results {
            guard let url = item.value(forAttribute: NSMetadataItemURLKey) as? URL,
                  url.deletingLastPathComponent().lastPathComponent == expectedParent,
                  let name = item.value(forAttribute: NSMetadataItemFSNameKey) as? String else { continue }
            names.insert(name)
        }
        return names
    }
}

/// Resumes a continuation exactly once, whichever of the notification or the timeout comes first.
private final class OnceGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Bool, Never>?
    var onFinish: (() -> Void)?

    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    func finish(_ value: Bool) {
        lock.lock()
        let pending = continuation
        continuation = nil
        let cleanup = onFinish
        onFinish = nil
        lock.unlock()
        cleanup?()
        pending?.resume(returning: value)
    }
}
