import Foundation

public enum NotebookFileError: Error, Equatable {
    case newerSchema(Int)
    case unsealedPrivateNote
}

/// Reads and writes the notebook as one JSON file. Writes are atomic so a crash mid-save never leaves half a file.
public enum NotebookFile {
    public static func encode(_ notebook: Notebook) throws -> Data {
        // Backstop: a private note is never written with readable text, and never without its sealed text.
        if notebook.notes.contains(where: { $0.audience == .private && (!$0.parts.isEmpty || $0.sealed == nil || $0.title != nil) }) {
            throw NotebookFileError.unsealedPrivateNote
        }
        // Nor is a For them answer to a private note: it would leave the private note's thread readable.
        let privateIDs = Set(notebook.notes.filter { $0.audience == .private }.map(\.id))
        if notebook.notes.contains(where: { $0.audience == .forThem && $0.replyTo.map(privateIDs.contains) == true }) {
            throw NotebookFileError.unsealedPrivateNote
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        // Always written as the current version, so an older build refuses the file instead of dropping new fields.
        var stamped = notebook
        stamped.schemaVersion = Notebook.currentSchemaVersion
        return try encoder.encode(stamped)
    }

    private struct VersionOnly: Decodable { var schemaVersion: Int }

    public static func decode(_ data: Data) throws -> Notebook {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        // Check the version first, so a newer file that this version can't parse is never mistaken for a damaged one.
        if let version = try? decoder.decode(VersionOnly.self, from: data), version.schemaVersion > Notebook.currentSchemaVersion {
            throw NotebookFileError.newerSchema(version.schemaVersion)
        }
        return try decoder.decode(Notebook.self, from: data)
    }

    public static func load(from url: URL) throws -> Notebook {
        guard FileManager.default.fileExists(atPath: url.path) else { return Notebook() }
        return try decode(Data(contentsOf: url))
    }

    /// The second copy, kept beside the notebook ("notebook.previous.json").
    public static func previousURL(for url: URL) -> URL {
        let stem = url.deletingPathExtension().lastPathComponent
        return url.deletingLastPathComponent().appendingPathComponent(stem + ".previous.json")
    }

    /// Where an unreadable notebook file is moved, so it is never overwritten ("notebook.damaged-<seconds>.json").
    public static func damagedURL(for url: URL, at date: Date) -> URL {
        let stem = url.deletingPathExtension().lastPathComponent
        let stamp = Int(date.timeIntervalSince1970)
        return url.deletingLastPathComponent().appendingPathComponent("\(stem).damaged-\(stamp).json")
    }

    /// Loads the notebook. If it can't be read (and is not from a newer version), the unreadable file is moved
    /// aside, never deleted, and the second copy is loaded instead. Returns whether the second copy was used.
    public static func loadWithFallback(from url: URL, now: Date = Date()) throws -> (notebook: Notebook, recovered: Bool) {
        let fm = FileManager.default
        let previous = previousURL(for: url)
        // Main file missing but a second copy exists (for example after a recovery that wasn't saved yet): use it,
        // never start an empty notebook over it.
        if !fm.fileExists(atPath: url.path), fm.fileExists(atPath: previous.path) {
            return (try decode(Data(contentsOf: previous)), true)
        }
        do {
            return (try load(from: url), false)
        } catch let error as NotebookFileError {
            throw error
        } catch {
            guard fm.fileExists(atPath: previous.path) else { throw error }
            let recovered = try decode(Data(contentsOf: previous))
            try fm.moveItem(at: url, to: damagedURL(for: url, at: now))
            return (recovered, true)
        }
    }

    /// Writes the notebook twice, atomically: the second copy first, then the main file. Both always hold the
    /// latest notebook, so a deleted note or a note made private leaves both at once, and a later fault in either
    /// file still leaves a good copy.
    public static func save(_ notebook: Notebook, to url: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try encode(notebook)
        try data.write(to: previousURL(for: url), options: [.atomic])
        try data.write(to: url, options: [.atomic])
    }
}
