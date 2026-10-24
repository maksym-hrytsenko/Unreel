import Foundation
import Security

/// Keychain copy of the protection lock. Keychain items outlive app deletion, so reinstalling
/// Unreel with the same bundle ID and team restores an active lock.
enum LockKeychain {
    private static let service = "com.maksymhrytsenko.unreel.protection-lock"
    private static let account = "lock"

    private static var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static func load() -> ProtectionLock? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(ProtectionLock.self, from: data)
    }

    static func save(_ lock: ProtectionLock?) {
        SecItemDelete(baseQuery as CFDictionary)
        guard let lock, let data = try? JSONEncoder().encode(lock) else { return }
        var item = baseQuery
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }
}
