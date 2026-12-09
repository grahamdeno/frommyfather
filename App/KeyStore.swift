import Foundation
import Security

/// Holds the key that seals private notes, in the synced iCloud Keychain.
///
/// Decision (9 Dec 2026): synced Keychain, not a key bound to the current Face ID. The key survives a new phone
/// through iCloud Keychain, and Apple's Legacy Contacts cannot reach iCloud Keychain, so private notes stay closed
/// to the family after death. Anyone with the phone and its passcode could read them, as with everything else on it.
///
/// Rules (review 1, R1-3 and R1-30):
/// - `load()` never creates a key. Reading a private note only ever loads.
/// - `create()` is called only by `NotebookStore` when the notebook has no key fingerprint and no sealed notes, so a
///   second key can never be made while notes sealed with the first exist (for example on a new phone where the
///   notebook arrives before iCloud Keychain does).
/// - Accessible when unlocked: the key is only used in the foreground. This class also syncs.
///
/// Never change `service` or `account`: every sealed note would be orphaned.
enum KeyStore {
    private static let service = "com.grahamdeno.kept.private-notes"
    private static let account = "sealing-key-v1"

    enum Failure: Error {
        case keychain(OSStatus)
    }

    static func load() throws -> Data? {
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

    /// Stores a new key. If one already exists (made on another device and just synced), returns that one instead.
    static func create(_ fresh: Data) throws -> Data {
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanTrue as Any,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
            kSecValueData as String: fresh
        ]
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem, let existing = try load() { return existing }
        guard status == errSecSuccess else { throw Failure.keychain(status) }
        return fresh
    }
}
