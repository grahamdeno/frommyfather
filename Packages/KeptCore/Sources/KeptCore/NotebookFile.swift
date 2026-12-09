import Foundation

public enum NotebookFileError: Error, Equatable {
    case newerSchema(Int)
    case unsealedPrivateNote
}

/// Reads and writes the notebook as one JSON file. Writes are atomic so a crash mid-save never leaves half a file.
public enum NotebookFile {
    public static func encode(_ notebook: Notebook) throws -> Data {
        // Backstop: a private note is never written with readable text.
        if notebook.notes.contains(where: { $0.audience == .private && !$0.parts.isEmpty }) {
            throw NotebookFileError.unsealedPrivateNote
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(notebook)
    }

    public static func decode(_ data: Data) throws -> Notebook {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let notebook = try decoder.decode(Notebook.self, from: data)
        if notebook.schemaVersion > Notebook.currentSchemaVersion {
            throw NotebookFileError.newerSchema(notebook.schemaVersion)
        }
        return notebook
    }

    public static func load(from url: URL) throws -> Notebook {
        guard FileManager.default.fileExists(atPath: url.path) else { return Notebook() }
        return try decode(Data(contentsOf: url))
    }

    /// The previous good copy, kept beside the notebook.
    public static func previousURL(for url: URL) -> URL {
        url.deletingPathExtension().appendingPathExtension("previous.json")
    }

    /// Loads the notebook; if it can't be read (but is not from a newer version), loads the previous copy instead.
    /// Returns whether the previous copy was used.
    public static func loadWithFallback(from url: URL) throws -> (notebook: Notebook, recovered: Bool) {
        do {
            return (try load(from: url), false)
        } catch let error as NotebookFileError {
            throw error
        } catch {
            let previous = previousURL(for: url)
            guard FileManager.default.fileExists(atPath: previous.path) else { throw error }
            return (try decode(Data(contentsOf: previous)), true)
        }
    }

    /// Writes atomically, after keeping the current file as the previous copy (only if it still reads).
    public static func save(_ notebook: Notebook, to url: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try encode(notebook)
        if let current = try? Data(contentsOf: url), (try? decode(current)) != nil {
            try current.write(to: previousURL(for: url), options: [.atomic])
        }
        try data.write(to: url, options: [.atomic])
    }
}
