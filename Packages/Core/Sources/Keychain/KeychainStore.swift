import Foundation

/// Mockable secure key/value storage.
public protocol KeychainStore {
    func setData(_ data: Data, forKey key: String) throws
    func data(forKey key: String) throws -> Data?
    func removeValue(forKey key: String) throws
    func removeAll() throws
}

public extension KeychainStore {
    func setString(_ value: String, forKey key: String) throws {
        try setData(Data(value.utf8), forKey: key)
    }

    func string(forKey key: String) throws -> String? {
        guard let data = try data(forKey: key) else { return nil }
        guard let value = String(data: data, encoding: .utf8) else {
            throw KeychainError.invalidStringEncoding
        }
        return value
    }
}

/// Keychain-specific failures. `unexpectedStatus` preserves the original
/// Security.framework `OSStatus` for diagnostics.
public enum KeychainError: Error, Equatable {
    case unexpectedStatus(OSStatus)
    case invalidData
    case invalidStringEncoding
}
