import XCTest
@testable import SecurityKit

final class ReadyFlagTests: XCTestCase {

    func testInitiallyNotSet() {
        let flag = ReadyFlag(name: "test")
        XCTAssertFalse(flag.isSet)
    }

    func testSetMakesReady() {
        let flag = ReadyFlag(name: "test")
        flag.set()
        XCTAssertTrue(flag.isSet)
    }

    func testSetIsIdempotent() {
        let flag = ReadyFlag(name: "test")
        flag.set()
        flag.set() // should not crash or re-fire
        XCTAssertTrue(flag.isSet)
    }

    func testSyncCallbackAfterSet() {
        let flag = ReadyFlag(name: "test")
        flag.set()

        var called = false
        flag.runNowOrWhenDidBecomeReadySync { called = true }
        XCTAssertTrue(called)
    }

    func testSyncCallbackBeforeSet() {
        let flag = ReadyFlag(name: "test")

        var called = false
        flag.runNowOrWhenDidBecomeReadySync { called = true }
        XCTAssertFalse(called)

        flag.set()
        XCTAssertTrue(called)
    }

    func testAsyncCallbackAfterSet() {
        let flag = ReadyFlag(name: "test")
        flag.set()

        let expectation = expectation(description: "async callback")
        flag.asyncStaggerInterval = 0
        flag.runNowOrWhenDidBecomeReadyAsync {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testAsyncCallbackBeforeSet() {
        let flag = ReadyFlag(name: "test")
        flag.asyncStaggerInterval = 0

        let expectation = expectation(description: "async callback")
        flag.runNowOrWhenDidBecomeReadyAsync {
            expectation.fulfill()
        }

        flag.set()
        wait(for: [expectation], timeout: 2.0)
    }

    func testMultipleCallbacks() {
        let flag = ReadyFlag(name: "test")
        var callOrder: [Int] = []

        flag.runNowOrWhenDidBecomeReadySync { callOrder.append(1) }
        flag.runNowOrWhenDidBecomeReadySync { callOrder.append(2) }
        flag.runNowOrWhenDidBecomeReadySync { callOrder.append(3) }

        flag.set()

        XCTAssertEqual(callOrder, [1, 2, 3])
    }

    func testWillBecomeReadyRunsFirst() {
        let flag = ReadyFlag(name: "test")
        var callOrder: [String] = []

        flag.runNowOrWhenWillBecomeReady { callOrder.append("will") }
        flag.runNowOrWhenDidBecomeReadySync { callOrder.append("sync") }

        flag.set()

        XCTAssertEqual(callOrder, ["will", "sync"])
    }

    func testConcurrentRegistration() {
        let flag = ReadyFlag(name: "test")
        let group = DispatchGroup()
        let queue = DispatchQueue(label: "test.concurrent", attributes: .concurrent)

        for _ in 0..<100 {
            group.enter()
            queue.async {
                flag.runNowOrWhenDidBecomeReadySync { }
                group.leave()
            }
        }

        group.wait()
        flag.set()
        XCTAssertTrue(flag.isSet)
    }
}

// MARK: - CryptoProvider Tests

final class CryptoProviderTests: XCTestCase {

    func testRandomBytesLength() {
        let data = CryptoProvider.randomBytes(count: 32)
        XCTAssertEqual(data.count, 32)
    }

    func testRandomBytesAreDifferent() {
        let a = CryptoProvider.randomBytes(count: 32)
        let b = CryptoProvider.randomBytes(count: 32)
        XCTAssertNotEqual(a, b)
    }

    func testAESGCMEncryptDecrypt() throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let plaintext = Data("Hello, Signal!".utf8)

        let encrypted = try CryptoProvider.encryptAESGCM(data: plaintext, key: key)
        XCTAssertNotEqual(encrypted, plaintext)

        let decrypted = try CryptoProvider.decryptAESGCM(sealedData: encrypted, key: key)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testAESGCMWrongKey() throws {
        let key1 = CryptoProvider.randomBytes(count: 32)
        let key2 = CryptoProvider.randomBytes(count: 32)
        let plaintext = Data("Secret".utf8)

        let encrypted = try CryptoProvider.encryptAESGCM(data: plaintext, key: key1)

        XCTAssertThrowsError(try CryptoProvider.decryptAESGCM(sealedData: encrypted, key: key2))
    }

    func testAESGCMInvalidKeyLength() {
        let shortKey = CryptoProvider.randomBytes(count: 16) // wrong length
        let data = Data("test".utf8)

        XCTAssertThrowsError(try CryptoProvider.encryptAESGCM(data: data, key: shortKey))
    }

    func testHMACSHA256() {
        let key = CryptoProvider.randomBytes(count: 32)
        let data = Data("test message".utf8)

        let mac1 = CryptoProvider.hmacSHA256(data: data, key: key)
        let mac2 = CryptoProvider.hmacSHA256(data: data, key: key)

        XCTAssertEqual(mac1, mac2)
        XCTAssertEqual(mac1.count, 32)
    }

    func testHMACVerification() {
        let key = CryptoProvider.randomBytes(count: 32)
        let data = Data("test message".utf8)
        let mac = CryptoProvider.hmacSHA256(data: data, key: key)

        XCTAssertTrue(CryptoProvider.verifyHMAC(data: data, key: key, expectedMAC: mac))

        let wrongKey = CryptoProvider.randomBytes(count: 32)
        XCTAssertFalse(CryptoProvider.verifyHMAC(data: data, key: wrongKey, expectedMAC: mac))
    }

    func testSHA256() {
        let hash = CryptoProvider.sha256("hello")
        XCTAssertEqual(hash.count, 32)

        // SHA-256 of "hello" is known
        let hash2 = CryptoProvider.sha256("hello")
        XCTAssertEqual(hash, hash2)
    }

    func testFileEncryption() throws {
        let fileKey = CryptoProvider.generateFileKey()
        XCTAssertEqual(fileKey.count, 64)

        let plaintext = Data("Attachment data".utf8)
        let encrypted = try CryptoProvider.encryptFile(data: plaintext, fileKey: fileKey)

        // Encrypted should be larger (nonce + tag + hmac overhead)
        XCTAssertGreaterThan(encrypted.count, plaintext.count)

        let decrypted = try CryptoProvider.decryptFile(sealedData: encrypted, fileKey: fileKey)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testFileEncryptionTamperDetection() throws {
        let fileKey = CryptoProvider.generateFileKey()
        let plaintext = Data("Important data".utf8)
        let encrypted = try CryptoProvider.encryptFile(data: plaintext, fileKey: fileKey)

        // Tamper with the encrypted data
        var tampered = encrypted
        tampered[10] ^= 0xFF

        XCTAssertThrowsError(try CryptoProvider.decryptFile(sealedData: tampered, fileKey: fileKey))
    }

    func testSplitKey() {
        let combined = CryptoProvider.generateFileKey()
        let split = CryptoProvider.splitKey(combined)

        XCTAssertNotNil(split)
        XCTAssertEqual(split!.aesKey.count, 32)
        XCTAssertEqual(split!.hmacKey.count, 32)
    }

    func testSplitKeyInvalidLength() {
        let short = CryptoProvider.randomBytes(count: 16)
        XCTAssertNil(CryptoProvider.splitKey(short))
    }
}

// MARK: - KeychainManager Tests

final class KeychainManagerTests: XCTestCase {

    var keychain: KeychainManager!

    override func setUp() {
        super.setUp()
        keychain = KeychainManager(service: "test.securitykit.\(UUID().uuidString)")
    }

    override func tearDown() {
        try? keychain.removeAll()
        super.tearDown()
    }

    func testSaveAndLoad() throws {
        let data = Data("secret value".utf8)
        try keychain.save(data: data, forKey: "test-key")

        let loaded = try keychain.load(forKey: "test-key")
        XCTAssertEqual(loaded, data)
    }

    func testSaveAndLoadString() throws {
        try keychain.saveString("hello", forKey: "string-key")
        let loaded = try keychain.loadString(forKey: "string-key")
        XCTAssertEqual(loaded, "hello")
    }

    func testLoadMissingThrows() {
        XCTAssertThrowsError(try keychain.load(forKey: "nonexistent"))
    }

    func testContains() throws {
        XCTAssertFalse(keychain.contains(key: "test-key"))
        try keychain.saveString("value", forKey: "test-key")
        XCTAssertTrue(keychain.contains(key: "test-key"))
    }

    func testRemove() throws {
        try keychain.saveString("value", forKey: "test-key")
        try keychain.remove(forKey: "test-key")
        XCTAssertFalse(keychain.contains(key: "test-key"))
    }

    func testUpdateExisting() throws {
        try keychain.saveString("first", forKey: "test-key")
        try keychain.saveString("second", forKey: "test-key")
        let loaded = try keychain.loadString(forKey: "test-key")
        XCTAssertEqual(loaded, "second")
    }

    func testGenerateDatabaseKey() throws {
        let key = try keychain.generateDatabaseKey()
        XCTAssertEqual(key.count, 48)

        // Second call should return same key
        let key2 = try keychain.generateDatabaseKey()
        XCTAssertEqual(key, key2)
    }

    func testGenerateServiceKey() throws {
        let key = try keychain.generateServiceKey(forPurpose: "encryption")
        XCTAssertEqual(key.count, 64)
    }
}

// MARK: - EncryptedFileStore Tests

final class EncryptedFileStoreTests: XCTestCase {

    var store: EncryptedFileStore!
    var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("EncryptedFileStoreTests-\(UUID().uuidString)")
        store = EncryptedFileStore(directoryURL: tempDir.appendingPathComponent("files"))
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testSaveAndLoad() throws {
        let plaintext = Data("Secret attachment data".utf8)
        let keyID = try store.save(data: plaintext, as: "test.enc")

        let loaded = try store.load(filename: "test.enc", keyID: keyID)
        XCTAssertEqual(loaded, plaintext)
    }

    func testSaveWithCustomKeyID() throws {
        let plaintext = Data("Custom key ID".utf8)
        let keyID = "my-custom-key"
        let returnedID = try store.save(data: plaintext, as: "custom.enc", keyID: keyID)

        XCTAssertEqual(returnedID, keyID)
        let loaded = try store.load(filename: "custom.enc", keyID: keyID)
        XCTAssertEqual(loaded, plaintext)
    }

    func testFileExists() throws {
        XCTAssertFalse(store.fileExists("test.enc"))
        _ = try store.save(data: Data("test".utf8), as: "test.enc")
        XCTAssertTrue(store.fileExists("test.enc"))
    }

    func testDelete() throws {
        let keyID = try store.save(data: Data("test".utf8), as: "test.enc")
        try store.delete(filename: "test.enc", keyID: keyID)
        XCTAssertFalse(store.fileExists("test.enc"))
    }

    func testLoadMissingFile() {
        XCTAssertThrowsError(try store.load(filename: "missing.enc", keyID: "key"))
    }

    func testLoadMissingKey() throws {
        _ = try store.save(data: Data("test".utf8), as: "test.enc")
        XCTAssertThrowsError(try store.load(filename: "test.enc", keyID: "wrong-key"))
    }

    func testLargeData() throws {
        let largeData = CryptoProvider.randomBytes(count: 1024 * 1024) // 1MB
        let keyID = try store.save(data: largeData, as: "large.enc")
        let loaded = try store.load(filename: "large.enc", keyID: keyID)
        XCTAssertEqual(loaded, largeData)
    }
}

// MARK: - SecurityBootstrapper Tests

final class SecurityBootstrapperTests: XCTestCase {

    func testEmptyBootstrap() throws {
        let bootstrapper = SecurityBootstrapper()
        try bootstrapper.start()
        XCTAssertTrue(bootstrapper.isComplete)
        XCTAssertTrue(bootstrapper.readyFlag.isSet)
    }

    func testSingleStep() throws {
        let bootstrapper = SecurityBootstrapper()
        var executed = false
        bootstrapper.addStep("init") { executed = true }
        try bootstrapper.start()
        XCTAssertTrue(executed)
        XCTAssertEqual(bootstrapper.completedSteps, ["init"])
    }

    func testDependencyOrdering() throws {
        let bootstrapper = SecurityBootstrapper()
        var order: [String] = []

        bootstrapper.addStep("C", dependsOn: ["A", "B"]) { order.append("C") }
        bootstrapper.addStep("A") { order.append("A") }
        bootstrapper.addStep("B", dependsOn: ["A"]) { order.append("B") }

        try bootstrapper.start()

        XCTAssertEqual(order, ["A", "B", "C"])
    }

    func testCircularDependencyThrows() {
        let bootstrapper = SecurityBootstrapper()
        bootstrapper.addStep("A", dependsOn: ["B"]) { }
        bootstrapper.addStep("B", dependsOn: ["A"]) { }

        XCTAssertThrowsError(try bootstrapper.start())
    }

    func testMissingDependencyThrows() {
        let bootstrapper = SecurityBootstrapper()
        bootstrapper.addStep("A", dependsOn: ["missing"]) { }

        XCTAssertThrowsError(try bootstrapper.start())
    }

    func testStepFailurePropagates() {
        let bootstrapper = SecurityBootstrapper()
        bootstrapper.addStep("failing") { throw NSError(domain: "test", code: 1) }

        XCTAssertThrowsError(try bootstrapper.start())
        XCTAssertEqual(bootstrapper.failedSteps.count, 1)
    }

    func testDoubleStartThrows() throws {
        let bootstrapper = SecurityBootstrapper()
        try bootstrapper.start()
        XCTAssertThrowsError(try bootstrapper.start())
    }

    func testAsyncStart() {
        let bootstrapper = SecurityBootstrapper()
        var executed = false
        bootstrapper.addStep("async-step") { executed = true }

        let expectation = expectation(description: "async completion")
        bootstrapper.startAsync { result in
            XCTAssertTrue(executed)
            switch result {
            case .success: break
            case .failure(let error): XCTFail("Unexpected error: \(error)")
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5.0)
    }
}

// MARK: - SSLPinningDelegate Tests

final class SSLPinningDelegateTests: XCTestCase {

    func testSystemDefaultCreation() {
        let delegate = SSLPinningDelegate.systemDefault
        XCTAssertTrue(delegate.useSystemTrust)
        XCTAssertTrue(delegate.pinnedCertificates.isEmpty)
        XCTAssertTrue(delegate.rejectedSPKIs.isEmpty)
    }

    func testCustomPinning() {
        let delegate = SSLPinningDelegate(
            pinnedCertificates: [],
            rejectedSPKIs: [Data([1, 2, 3])]
        )
        XCTAssertFalse(delegate.useSystemTrust)
        XCTAssertEqual(delegate.rejectedSPKIs.count, 1)
    }

    func testHexString() {
        let data = Data([0xDE, 0xAD, 0xBE, 0xEF])
        XCTAssertEqual(data.hexString, "deadbeef")
    }

    func testHexDataInit() {
        let data = Data(hexString: "deadbeef")
        XCTAssertNotNil(data)
        XCTAssertEqual(data, Data([0xDE, 0xAD, 0xBE, 0xEF]))
    }

    func testHexDataInvalidInit() {
        let data = Data(hexString: "xyz")
        XCTAssertNil(data)
    }
}
