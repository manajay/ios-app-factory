import Foundation
import Security
import XCTest
@testable import Keychain

final class KeychainStoreTests: XCTestCase {
    func testStringAndDataRoundTripAndOverwrite() throws {
        let operations = FakeKeychainOperations()
        let store = SystemKeychainStore(service: "com.example.tests", operations: operations)

        try store.setString("secret", forKey: "token")
        XCTAssertEqual(try store.string(forKey: "token"), "secret")
        XCTAssertEqual(operations.values["token"], Data("secret".utf8))

        let binary = Data([0x00, 0x01, 0xFF])
        try store.setData(binary, forKey: "token")
        XCTAssertEqual(try store.data(forKey: "token"), binary)
        XCTAssertEqual(operations.updateCount, 1)

        try store.removeValue(forKey: "token")
        XCTAssertNil(try store.data(forKey: "token"))
        XCTAssertNoThrow(try store.removeValue(forKey: "token"))
    }

    func testMissingKeyReturnsNil() throws {
        let store = SystemKeychainStore(
            service: "com.example.tests",
            operations: FakeKeychainOperations()
        )
        XCTAssertNil(try store.string(forKey: "missing"))
    }

    func testUnexpectedSecurityStatusIsPropagated() {
        let operations = FakeKeychainOperations()
        operations.fetchStatus = errSecAuthFailed
        let store = SystemKeychainStore(service: "com.example.tests", operations: operations)

        XCTAssertThrowsError(try store.data(forKey: "token")) { error in
            XCTAssertEqual(
                error as? KeychainError,
                .unexpectedStatus(errSecAuthFailed)
            )
        }
    }

    func testRealKeychainStringAndDataRoundTrip() throws {
        let service = "com.appfactory.core.tests.\(UUID().uuidString)"
        let store = SystemKeychainStore(service: service)
        defer { try? store.removeAll() }

        do {
            try store.removeAll()
            try store.setString("real-secret", forKey: "token")
            XCTAssertEqual(try store.string(forKey: "token"), "real-secret")

            let data = Data([0x10, 0x20, 0x30])
            try store.setData(data, forKey: "blob")
            XCTAssertEqual(try store.data(forKey: "blob"), data)
        } catch KeychainError.unexpectedStatus(errSecMissingEntitlement) {
            throw XCTSkip("Host does not permit keychain access for this test bundle")
        }
    }
}

private final class FakeKeychainOperations: KeychainOperations {
    var values: [String: Data] = [:]
    var fetchStatus: OSStatus = errSecSuccess
    private(set) var updateCount = 0

    func copyMatching(_ query: [String: Any]) -> (OSStatus, Data?) {
        if fetchStatus != errSecSuccess { return (fetchStatus, nil) }
        guard let account = query[kSecAttrAccount as String] as? String else {
            return (errSecParam, nil)
        }
        guard let value = values[account] else { return (errSecItemNotFound, nil) }
        return (errSecSuccess, value)
    }

    func add(_ attributes: [String: Any]) -> OSStatus {
        guard let account = attributes[kSecAttrAccount as String] as? String,
              let data = attributes[kSecValueData as String] as? Data else {
            return errSecParam
        }
        if values[account] != nil { return errSecDuplicateItem }
        values[account] = data
        return errSecSuccess
    }

    func update(_ query: [String: Any], attributes: [String: Any]) -> OSStatus {
        guard let account = query[kSecAttrAccount as String] as? String,
              let data = attributes[kSecValueData as String] as? Data else {
            return errSecParam
        }
        values[account] = data
        updateCount += 1
        return errSecSuccess
    }

    func delete(_ query: [String: Any]) -> OSStatus {
        if let account = query[kSecAttrAccount as String] as? String {
            values.removeValue(forKey: account)
        } else {
            values.removeAll()
        }
        return errSecSuccess
    }
}
