import Foundation
import Security

/// Controls when a keychain item can be read.
public enum KeychainAccessibility: Sendable {
    case afterFirstUnlock
    case whenUnlocked
    case afterFirstUnlockThisDeviceOnly
    case whenUnlockedThisDeviceOnly

    var securityValue: CFString {
        switch self {
        case .afterFirstUnlock:
            return kSecAttrAccessibleAfterFirstUnlock
        case .whenUnlocked:
            return kSecAttrAccessibleWhenUnlocked
        case .afterFirstUnlockThisDeviceOnly:
            return kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        case .whenUnlockedThisDeviceOnly:
            return kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }
    }
}

/// Internal Security.framework boundary, injectable for deterministic tests.
protocol KeychainOperations {
    func copyMatching(_ query: [String: Any]) -> (OSStatus, Data?)
    func add(_ attributes: [String: Any]) -> OSStatus
    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus
    func delete(_ query: [String: Any]) -> OSStatus
}

/// Generic-password keychain implementation. A fixed service separates this
/// library's items from other credentials stored by the host application.
public final class SystemKeychainStore: KeychainStore {
    private let service: String
    private let accessGroup: String?
    private let accessibility: KeychainAccessibility
    private let operations: KeychainOperations

    public init(
        service: String = Bundle.main.bundleIdentifier ?? "com.appfactory.core",
        accessGroup: String? = nil,
        accessibility: KeychainAccessibility = .afterFirstUnlock
    ) {
        self.service = service
        self.accessGroup = accessGroup
        self.accessibility = accessibility
        self.operations = SystemKeychainOperations()
    }

    init(
        service: String,
        accessGroup: String? = nil,
        accessibility: KeychainAccessibility = .afterFirstUnlock,
        operations: KeychainOperations
    ) {
        self.service = service
        self.accessGroup = accessGroup
        self.accessibility = accessibility
        self.operations = operations
    }

    public func setData(_ data: Data, forKey key: String) throws {
        let query = baseQuery(account: key)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = accessibility.securityValue

        var status = operations.add(attributes)
        if status == errSecDuplicateItem {
            // Accessibility belongs in the add attributes, not the update query.
            let updateAttributes: [String: Any] = [kSecValueData as String: data]
            status = operations.update(query, attributes: updateAttributes)
        }
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func data(forKey key: String) throws -> Data? {
        var query = baseQuery(account: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        let result = operations.copyMatching(query)
        if result.0 == errSecItemNotFound { return nil }
        guard result.0 == errSecSuccess else {
            throw KeychainError.unexpectedStatus(result.0)
        }
        guard let data = result.1 else { throw KeychainError.invalidData }
        return data
    }

    public func removeValue(forKey key: String) throws {
        let status = operations.delete(baseQuery(account: key))
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func removeAll() throws {
        let status = operations.delete(baseQuery(account: nil))
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    private func baseQuery(account: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        if let account {
            query[kSecAttrAccount as String] = account
        }
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }
}

private final class SystemKeychainOperations: KeychainOperations {
    func copyMatching(_ query: [String: Any]) -> (OSStatus, Data?) {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        return (status, result as? Data)
    }

    func add(_ attributes: [String: Any]) -> OSStatus {
        SecItemAdd(attributes as CFDictionary, nil)
    }

    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus {
        SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        SecItemDelete(query as CFDictionary)
    }
}

public typealias Keychain = SystemKeychainStore
