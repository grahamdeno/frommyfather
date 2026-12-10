import CryptoKit
import Foundation

public enum SealerError: Error, Equatable {
    case cannotOpen
}

/// Encrypts and decrypts the parts of a private note with AES-GCM. The key itself is held by the app in the
/// synced iCloud Keychain (`KeyStore` in the app target); this type never stores it.
public struct Sealer {
    private let key: SymmetricKey

    public init(keyData: Data) {
        self.key = SymmetricKey(data: keyData)
    }

    /// A one-way fingerprint of a key, stored in the notebook to tell which key sealed its private notes.
    public static func fingerprint(of keyData: Data) -> String {
        SHA256.hash(data: Data("frommyfather-key-check".utf8) + keyData).map { String(format: "%02x", $0) }.joined()
    }

    public static func newKeyData() -> Data {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    public func seal(_ parts: [NotePart]) throws -> Data {
        let plain = try JSONEncoder().encode(parts)
        guard let combined = try AES.GCM.seal(plain, using: key).combined else { throw SealerError.cannotOpen }
        return combined
    }

    public func open(_ sealed: Data) throws -> [NotePart] {
        do {
            let box = try AES.GCM.SealedBox(combined: sealed)
            let plain = try AES.GCM.open(box, using: key)
            return try JSONDecoder().decode([NotePart].self, from: plain)
        } catch {
            throw SealerError.cannotOpen
        }
    }
}

/// Turns a note being saved into what is stored: a private note's text is sealed and its parts cleared.
public enum NoteSealing {
    public static func prepare(_ note: Note, with sealer: Sealer?) throws -> Note {
        var stored = note
        guard note.audience == .private else {
            stored.sealed = nil
            return stored
        }
        guard let sealer else { throw SealerError.cannotOpen }
        var toSeal = note.parts
        if let title = note.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            toSeal.insert(NotePart(label: NotePart.titleLabel, text: title), at: 0)
        }
        stored.sealed = try sealer.seal(toSeal)
        stored.parts = []
        stored.title = nil
        return stored
    }

    /// Splits opened parts back into a title (if one was sealed) and the note's own parts.
    public static func split(_ opened: [NotePart]) -> (title: String?, parts: [NotePart]) {
        guard let first = opened.first, first.label == NotePart.titleLabel else { return (nil, opened) }
        return (first.text, Array(opened.dropFirst()))
    }
}
