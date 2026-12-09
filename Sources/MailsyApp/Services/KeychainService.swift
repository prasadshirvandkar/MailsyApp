import Foundation
import Security

enum KeychainError: LocalizedError {
    case unexpectedStatus(OSStatus)
    case encodingError

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return "Keychain error: \(message) (\(status))"
            }
            return "Keychain error: \(status)"
        case .encodingError:
            return "Failed to encode secret as UTF-8."
        }
    }
}

final class KeychainService {
    static let shared = KeychainService()
    private let serviceName = "com.mailsy.macapp"

    private init() {}

    func saveSecret(_ secret: String, forAccountID accountID: UUID, key: String) throws {
        guard let data = secret.data(using: .utf8) else {
            throw KeychainError.encodingError
        }
        let accountKey = "\(accountID.uuidString).\(key)"

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountKey
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var newItem = query
            newItem[kSecValueData as String] = data
            let addStatus = SecItemAdd(newItem as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(addStatus)
            }
        } else if status != errSecSuccess {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func getSecret(forAccountID accountID: UUID, key: String) -> String? {
        let accountKey = "\(accountID.uuidString).\(key)"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: accountKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func deleteSecrets(forAccountID accountID: UUID) {
        for key in ["password", "token", "oauth_refresh_token"] {
            let accountKey = "\(accountID.uuidString).\(key)"
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: serviceName,
                kSecAttrAccount as String: accountKey
            ]
            SecItemDelete(query as CFDictionary)
        }
    }
}
