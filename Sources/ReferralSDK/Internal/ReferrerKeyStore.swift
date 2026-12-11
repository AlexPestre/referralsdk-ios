import Foundation
import Security

/// Clé de parrain (mode SDK seul) rangée dans le Keychain de l'appareil.
/// Service : com.referralsdk.referrerkey.<apiKeyPublic>, compte : referrerId.
/// Accessible après le premier déverrouillage, jamais synchronisée (ThisDeviceOnly).
struct StoredReferrerKey: Codable, Equatable {
    let keyId: String
    let secret: String
}

enum ReferrerKeyStore {
    static func service(for apiKeyPublic: String) -> String {
        "com.referralsdk.referrerkey.\(apiKeyPublic)"
    }

    static func load(apiKeyPublic: String, referrerId: String) -> StoredReferrerKey? {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service(for: apiKeyPublic),
            kSecAttrAccount: referrerId,
            kSecReturnData:  true,
            kSecMatchLimit:  kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(StoredReferrerKey.self, from: data)
    }

    @discardableResult
    static func save(_ key: StoredReferrerKey, apiKeyPublic: String, referrerId: String) -> Bool {
        guard let data = try? JSONEncoder().encode(key) else { return false }
        let base: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service(for: apiKeyPublic),
            kSecAttrAccount: referrerId,
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData] = data
        add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        add[kSecAttrSynchronizable] = kCFBooleanFalse
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func delete(apiKeyPublic: String, referrerId: String) {
        let base: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service(for: apiKeyPublic),
            kSecAttrAccount: referrerId,
        ]
        SecItemDelete(base as CFDictionary)
    }
}
