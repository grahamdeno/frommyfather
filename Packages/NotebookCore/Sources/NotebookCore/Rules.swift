import Foundation

/// Decides whether the family copy may write into a folder. Pure logic, tested in NotebookCore.
///
/// A folder is ours only when its marker names this notebook. An unmarked folder may be claimed only when it holds
/// no year files and, for iCloud Drive, only after iCloud has listed the folder's contents this launch: right after
/// a reinstall the listing can arrive late, and claiming early would overwrite an earlier family copy.
public enum FolderOwnership {
    public enum Decision: Equatable {
        case write
        case otherNotebook
        case checking
    }

    public static let markerName = ".frommyfather-notebook"

    /// "Notes 2026.txt", or iCloud's placeholder for it before download (".Notes 2026.txt.icloud").
    public static func isYearFile(_ name: String) -> Bool {
        let real = realName(name)
        return real.range(of: #"^Notes \d{4}\.txt$"#, options: .regularExpression) != nil
    }

    /// The name of a file whether or not iCloud has downloaded it yet.
    public static func realName(_ name: String) -> String {
        guard name.hasPrefix("."), name.hasSuffix(".icloud") else { return name }
        let trimmed = String(name.dropFirst().dropLast(".icloud".count))
        return trimmed
    }

    /// - Parameters:
    ///   - markerOwner: the notebook named in a readable marker, if any.
    ///   - names: every file name known in the folder (local listing plus iCloud's listing), or nil when iCloud has
    ///     not finished listing it.
    public static func decide(me: UUID, markerOwner: UUID?, names: Set<String>?) -> Decision {
        if let markerOwner {
            return markerOwner == me ? .write : .otherNotebook
        }
        guard let names else { return .checking }
        let real = Set(names.map(realName))
        if real.contains(markerName) {
            // A marker exists but couldn't be read yet (still in iCloud). Wait for it.
            return .checking
        }
        // Every version writes a marker with its year files, so year files with no marker known means the marker
        // hasn't been listed or downloaded yet. Wait rather than call it another notebook's folder.
        if names.contains(where: isYearFile) { return .checking }
        return .write
    }
}

/// Decides how a private note may be sealed, given the key on this phone. Pure logic, tested in NotebookCore.
///
/// A new key is made only when no sealed note exists. If sealed notes exist, only the key that sealed them is used.
public enum KeyRule {
    public enum Decision: Equatable {
        /// Use the loaded key; `adopt` means record its fingerprint in the notebook.
        case use(adopt: Bool)
        case create
        case waitingForKeychain
        case mismatch
    }

    public static func decide(storedFingerprint: String?, hasSealedNotes: Bool, loadedFingerprint: String?) -> Decision {
        guard let loadedFingerprint else {
            return hasSealedNotes ? .waitingForKeychain : .create
        }
        if storedFingerprint == loadedFingerprint { return .use(adopt: false) }
        return hasSealedNotes ? .mismatch : .use(adopt: true)
    }
}
