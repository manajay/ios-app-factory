import Foundation
import Security

/// Enhanced keychain manager with key tiering and accessibility control.
///
/// Inspired by Signal iOS's key management:
/// - Database key: 48 bytes random, `AfterFirstUnlockThisDeviceOnly`
/// - File keys: stored inside encrypted database (not keychain)
/// - Service keys: purpose-specific keys derived from master key
public final class KeychainManager {

    // MARK: - Types

    /// Key accessibility levels matching iOS Keychain semantics.
    public enum Accessibility {
        /// Key available only when device is unlocked.
        case whenUnlocked
        /// Key available after first unlock, even when locked. Not synced.
        case afterFirstUnlockThisDeviceOnly
        /// Key available only when device is unlocked. Not synced.
        case whenUnlockedThisDeviceOnly

        var cfString: CFString {
            switch self {
            case .whenUnlocked: return kSecAttrAccessibleWhenUnlocked
            case .afterFirstUnlockThisDeviceOnly: return kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            case .whenUnlockedThisDeviceOnly: return kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            }
        }
    }

    public enum KeychainError: Error, Equatable {
        case itemNotFound
        case duplicateItem
        case unexpectedStatus(OSStatus)
        case dataConversionFailed
        case keyGenerationFailed
    }

    // MARK: - Properties

    private let service: String

    // MARK: - Init

    /// - Parameter service: Keychain service name (e.g. "com.app.securitykit").
    public init(service: String = "com.appfactory.securitykit") {
        self.service = service
    }

    // MARK: - Basic Operations

    /// Save data to keychain.
    public func save(data: Data, forKey key: String, accessibility: Accessibility = .afterFirstUnlockThisDeviceOnly) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrAccessible as String: accessibility.cfString,
            kSecValueData as String: data
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        switch status {
        case errSecSuccess:
            return
        case errSecDuplicateItem:
            // Update existing item
            let updateQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key
            ]
            let attributes: [String: Any] = [kSecValueData as String: data]
            let updateStatus = SecItemUpdate(updateQuery as CFDictionary, attributes as CFDictionary)
            guard updateStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(updateStatus)
            }
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    /// Load data from keychain.
    public func load(forKey key: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw KeychainError.dataConversionFailed }
            return data
        case errSecItemNotFound:
            throw KeychainError.itemNotFound
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    /// Remove a key from keychain.
    public func remove(forKey key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    /// Check if a key exists in keychain.
    public func contains(key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: false
        ]

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    // MARK: - Convenience

    /// Save a string value.
    public func saveString(_ value: String, forKey key: String, accessibility: Accessibility = .afterFirstUnlockThisDeviceOnly) throws {
        guard let data = value.data(using: .utf8) else { throw KeychainError.dataConversionFailed }
        try save(data: data, forKey: key, accessibility: accessibility)
    }

    /// Load a string value.
    public func loadString(forKey key: String) throws -> String {
        let data = try load(forKey: key)
        guard let string = String(data: data, encoding: .utf8) else { throw KeychainError.dataConversionFailed }
        return string
    }

    // MARK: - Key Management (Signal Pattern)

    /// Generate and store a database encryption key.
    ///
    /// Signal pattern: 48 bytes (32 key + 16 salt) stored in Keychain.
    /// Used as raw SQLCipher key without PBKDF2.
    public func generateDatabaseKey(forKey key: String = "databaseCipherKey") throws -> Data {
        if let existing = try? load(forKey: key) {
            return existing
        }
        let keyData = CryptoProvider.randomBytes(count: 48)
        try save(data: keyData, forKey: key, accessibility: .afterFirstUnlockThisDeviceOnly)
        return keyData
    }

    /// Generate and store a purpose-specific service key.
    public func generateServiceKey(forPurpose purpose: String) throws -> Data {
        if let existing = try? load(forKey: purpose) {
            return existing
        }
        let keyData = CryptoProvider.generateFileKey()
        try save(data: keyData, forKey: purpose, accessibility: .afterFirstUnlockThisDeviceOnly)
        return keyData
    }

    /// Remove all keys for this service.
    public func removeAll() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
