import XCTest
@testable import SecurityKit

// MARK: - RequestSigner Tests

final class RequestSignerTests: XCTestCase {

    func testHMACSignAndVerify() throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let signer = RequestSigner(mode: .hmac(secretKey: key))

        let request = URLRequest(url: URL(string: "https://api.bank.com/transfer?amount=100&to=123")!)
        let signedRequest = try signer.sign(request)

        // Should have signature headers
        XCTAssertNotNil(signedRequest.value(forHTTPHeaderField: "X-Timestamp"))
        XCTAssertNotNil(signedRequest.value(forHTTPHeaderField: "X-Nonce"))
        XCTAssertNotNil(signedRequest.value(forHTTPHeaderField: "X-Signature"))

        // Verify should pass
        let isValid = try signer.verify(request: signedRequest)
        XCTAssertTrue(isValid)
    }

    func testTimestampFormat() throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let signer = RequestSigner(mode: .hmac(secretKey: key))

        let request = URLRequest(url: URL(string: "https://api.bank.com/test")!)
        let signedRequest = try signer.sign(request)

        let timestamp = signedRequest.value(forHTTPHeaderField: "X-Timestamp")!
        // Should be a valid Unix timestamp
        XCTAssertNotNil(Double(timestamp))
        let date = Date(timeIntervalSince1970: Double(timestamp)!)
        // Should be within the last minute
        XCTAssertTrue(abs(Date().timeIntervalSince(date)) < 60)
    }

    func testNonceIsUnique() throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let signer = RequestSigner(mode: .hmac(secretKey: key))

        let request = URLRequest(url: URL(string: "https://api.bank.com/test")!)

        let signed1 = try signer.sign(request)
        let signed2 = try signer.sign(request)

        let nonce1 = signed1.value(forHTTPHeaderField: "X-Nonce")!
        let nonce2 = signed2.value(forHTTPHeaderField: "X-Nonce")!

        XCTAssertNotEqual(nonce1, nonce2)
    }

    func testExpiredTimestampFails() throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let signer = RequestSigner(mode: .hmac(secretKey: key))
        signer.maxClockSkew = 1 // 1 second tolerance

        let request = URLRequest(url: URL(string: "https://api.bank.com/test")!)
        let signed = try signer.sign(request)

        // Tamper with timestamp to be old
        var tampered = signed
        let oldTimestamp = String(Int(Date().timeIntervalSince1970) - 3600)
        tampered.setValue(oldTimestamp, forHTTPHeaderField: "X-Timestamp")

        XCTAssertThrowsError(try signer.verify(request: tampered))
    }

    func testDifferentKeyProducesDifferentSignature() throws {
        let key1 = CryptoProvider.randomBytes(count: 32)
        let key2 = CryptoProvider.randomBytes(count: 32)

        let signer1 = RequestSigner(mode: .hmac(secretKey: key1))
        let signer2 = RequestSigner(mode: .hmac(secretKey: key2))

        let request = URLRequest(url: URL(string: "https://api.bank.com/test")!)

        let signed1 = try signer1.sign(request)
        let signed2 = try signer2.sign(request)

        let sig1 = signed1.value(forHTTPHeaderField: "X-Signature")!
        let sig2 = signed2.value(forHTTPHeaderField: "X-Signature")!

        XCTAssertNotEqual(sig1, sig2)
    }

    func testAsNetworkInterceptor() async throws {
        let key = CryptoProvider.randomBytes(count: 32)
        let signer = RequestSigner(mode: .hmac(secretKey: key))

        let request = URLRequest(url: URL(string: "https://api.bank.com/test")!)
        let adapted = try await signer.adapt(request)

        XCTAssertNotNil(adapted.value(forHTTPHeaderField: "X-Signature"))
    }
}

// MARK: - DeviceFingerprint Tests

final class DeviceFingerprintTests: XCTestCase {

    func testGenerateComponents() {
        let components = DeviceFingerprint.generate()

        XCTAssertFalse(components.vendorID.isEmpty)
        XCTAssertFalse(components.model.isEmpty)
        XCTAssertFalse(components.systemVersion.isEmpty)
        XCTAssertFalse(components.timezone.isEmpty)
        XCTAssertFalse(components.locale.isEmpty)
    }

    func testHashIsConsistent() {
        let hash1 = DeviceFingerprint.hash()
        let hash2 = DeviceFingerprint.hash()
        XCTAssertEqual(hash1, hash2)
    }

    func testHashIsSHA256Length() {
        let hash = DeviceFingerprint.hash()
        // SHA-256 produces 32 bytes = 64 hex chars
        XCTAssertEqual(hash.count, 64)
    }

    func testIsSameDevice() {
        let components = DeviceFingerprint.generate()
        XCTAssertTrue(DeviceFingerprint.isSameDevice(components, components))
    }

    func testDifferentDeviceDetected() {
        let base = DeviceFingerprint.generate()
        let different = DeviceFingerprint.Components(
            vendorID: "different-vendor",
            model: base.model,
            systemVersion: base.systemVersion,
            screenScale: base.screenScale,
            screenSize: base.screenSize,
            cpuCount: base.cpuCount,
            physicalMemory: base.physicalMemory,
            timezone: base.timezone,
            locale: base.locale
        )
        XCTAssertFalse(DeviceFingerprint.isSameDevice(base, different))
    }
}

// MARK: - JailbreakDetector Tests

#if canImport(UIKit)
final class JailbreakDetectorTests: XCTestCase {

    func testDetectionOnSimulator() {
        // On simulator, should not detect jailbreak
        let result = JailbreakDetector.detect()
        #if targetEnvironment(simulator)
        XCTAssertFalse(result.isJailbroken)
        XCTAssertTrue(result.signals.isEmpty)
        #else
        // On real device, result depends on actual state
        _ = result
        #endif
    }

    func testIsJailbrokenQuickCheck() {
        let quick = JailbreakDetector.isJailbroken
        let detailed = JailbreakDetector.detect()
        XCTAssertEqual(quick, detailed.isJailbroken)
    }

    func testDetectionResultSignals() {
        let result = JailbreakDetector.detect()
        // Each signal should have a raw value
        for signal in result.signals {
            XCTAssertFalse(signal.rawValue.isEmpty)
        }
    }
}
#endif
