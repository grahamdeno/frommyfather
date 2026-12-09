import Foundation

/// Where the family copy is written.
///
/// First choice: the app's folder in iCloud Drive ("Kept" in the Files app), which a Legacy Contact can reach.
/// If iCloud Drive is off, the copy goes to the app's own folder on the phone (visible in Files under
/// On My iPhone > Kept) and the For your family page says so plainly.
enum FamilyFolder {
    static let containerID = "iCloud.com.grahamdeno.kept"

    enum Place: String, Codable {
        case iCloudDrive
        case onThisPhone
    }

    struct Result: Codable, Equatable {
        var date: Date
        var place: Place
        var fileCount: Int
        var error: String?
    }

    /// "Kept 2026.txt" and the like: the only files the copy may remove.
    static func isYearFile(_ name: String) -> Bool {
        name.range(of: #"^Kept \d{4}\.txt$"#, options: .regularExpression) != nil
    }

    /// Writes every file, replacing older copies. Call off the main thread: the iCloud lookup can block.
    static func write(_ files: [String: String]) -> Result {
        let fm = FileManager.default
        let place: Place
        let folder: URL
        if let ubiquity = fm.url(forUbiquityContainerIdentifier: containerID) {
            place = .iCloudDrive
            folder = ubiquity.appendingPathComponent("Documents", isDirectory: true)
        } else {
            place = .onThisPhone
            folder = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            for (name, contents) in files {
                let url = folder.appendingPathComponent(name)
                try Data(contents.utf8).write(to: url, options: [.atomic])
            }
            // Remove year files this copy no longer writes (every note of that year deleted or made Private), so
            // text the person took back never stays in the family folder. Only Kept's own year files are touched.
            let existing = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in existing where isYearFile(name) && files[name] == nil {
                try fm.removeItem(at: folder.appendingPathComponent(name))
            }
            return Result(date: Date(), place: place, fileCount: files.count, error: nil)
        } catch {
            return Result(date: Date(), place: place, fileCount: 0, error: error.localizedDescription)
        }
    }
}
