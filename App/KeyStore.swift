import Foundation
import Security

/// Holds the key that seals private notes, in the synced iCloud Keychain.
///
/// Decision (9 Dec 2026): synced Keychain, not a key bound to the current Face ID. The key survives a new phone
/// through iCloud Keychain, and Apple's Legacy Contacts cannot reach iCloud Keychain, so private notes stay
/// closed to the family after death. Anyone with the phone and its passcode could read them, as with everything
/// else on the phone.
enum KeyStore {
    private static let service = "com.grahamdeno.kept.private-notes"
    private static let account = "sealing-key-v1"

    enum Failure: Error {
        case keychain(OSStatus)
    }

    /// Returns the existing key, or creates and stores a new one the first time.
    static func loadOrCreate() throws -> Data {
        if let existing = try load() { return existing }
        let fresh = KeyMaker.newKey()
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanTrue as Any,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData as String: fresh
        ]
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem, let existing = try load() { return existing }
        guard status == errSecSuccess else { throw Failure.keychain(status) }
        return fresh
    }

    private static func load() throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure.keychain(status) }
        return item as? Data
    }
}
