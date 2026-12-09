import Foundation

public enum NotebookFileError: Error, Equatable {
    case newerSchema(Int)
}

/// Reads and writes the notebook as one JSON file. Writes are atomic so a crash mid-save never leaves half a file.
public enum NotebookFile {
    public static func encode(_ notebook: Notebook) throws -> Data {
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

    public static func save(_ notebook: Notebook, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encode(notebook).write(to: url, options: [.atomic])
    }
}
