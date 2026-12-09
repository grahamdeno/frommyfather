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
/// - One key per notebook: the Keychain entry is named by the notebook's ID, so two notebooks on one Apple Account
///   (two phones that each started fresh) can never collide (review 2, R2-4).
///
/// Never change `service` or the account format: every sealed note would be orphaned.
enum KeyStore {
    private static let service = "com.grahamdeno.frommyfather.private-notes"

    private static func account(for notebookID: UUID) -> String { "sealing-key-v1-\(notebookID.uuidString)" }

    enum Failure: Error {
        case keychain(OSStatus)
    }

    static func load(notebookID: UUID) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account(for: notebookID),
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
    static func create(_ fresh: Data, notebookID: UUID) throws -> Data {
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account(for: notebookID),
            kSecAttrSynchronizable as String: kCFBooleanTrue as Any,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
            kSecValueData as String: fresh
        ]
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem, let existing = try load(notebookID: notebookID) { return existing }
        guard status == errSecSuccess else { throw Failure.keychain(status) }
        return fresh
    }
}
