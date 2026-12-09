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
