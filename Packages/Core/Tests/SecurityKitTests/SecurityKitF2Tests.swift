import XCTest
@testable import SecurityKit

// MARK: - BiometricAuth Tests

final class BiometricAuthTests: XCTestCase {

    func testDetectAuthType() {
        // On simulator, biometry is typically not available
        let authType = BiometricAuth.detectAuthType()
        // Just verify it doesn't crash — result depends on device
        _ = authType
    }

    func testCanAuthenticate() {
        // On simulator, this may return false
        let canAuth = BiometricAuth.canAuthenticate()
        _ = canAuth
    }

    func testAuthErrorMapping() {
        // Test error creation from known codes
        let error = BiometricAuth.AuthError.biometryNotAvailable
        XCTAssertEqual(error, .biometryNotAvailable)

        let canceled = BiometricAuth.AuthError.userCanceled
        XCTAssertEqual(canceled, .userCanceled)
    }
}

// MARK: - StringSanitizer Tests

final class StringSanitizerTests: XCTestCase {

    func testSanitizeNormalString() {
        let input = "Hello, World!"
        let result = StringSanitizer.sanitize(input)
        XCTAssertEqual(result, input)
    }

    func testSanitizeTruncatesLongStrings() {
        let input = String(repeating: "a", count: 20_000)
        let result = StringSanitizer.sanitize(input, maxLength: 100)
        XCTAssertEqual(result.count, 100)
    }

    func testSanitizeReplacesLongGraphemeClusters() {
        // Create a character with many combining characters (zalgo-like)
        var zalgo = "a"
        for _ in 0..<20 {
            zalgo += "\u{0300}" // combining grave accent
        }
        let result = StringSanitizer.sanitize(zalgo)
        // The zalgo character should be replaced
        XCTAssertTrue(result.contains("\u{FFFD}"))
    }

    func testIsExtremelyLongGraphemeCluster() {
        // Normal character
        XCTAssertFalse(StringSanitizer.isExtremelyLongGraphemeCluster("a"))
        XCTAssertFalse(StringSanitizer.isExtremelyLongGraphemeCluster("中"))
    }

    func testContainsBidiControls() {
        XCTAssertFalse(StringSanitizer.containsBidiControls("normal text"))
        XCTAssertTrue(StringSanitizer.containsBidiControls("text\u{202E}reversed"))
        XCTAssertTrue(StringSanitizer.containsBidiControls("text\u{200B}zero-width"))
    }

    func testStripBidiControls() {
        let input = "text\u{202E}reversed\u{200B}hidden"
        let result = StringSanitizer.stripBidiControls(input)
        XCTAssertEqual(result, "textreversedhidden")
    }

    func testIsSafeURL() {
        XCTAssertTrue(StringSanitizer.isSafeURL("https://example.com"))
        XCTAssertTrue(StringSanitizer.isSafeURL("https://www.google.com/search?q=test"))
    }

    func testUnsafeURLs() {
        XCTAssertFalse(StringSanitizer.isSafeURL("http://example.com")) // Not HTTPS
        XCTAssertFalse(StringSanitizer.isSafeURL("ftp://example.com")) // Not HTTPS
        XCTAssertFalse(StringSanitizer.isSafeURL("https://example.onion")) // Blocked TLD
        XCTAssertFalse(StringSanitizer.isSafeURL("https://example.localhost")) // Blocked TLD
        XCTAssertFalse(StringSanitizer.isSafeURL("not-a-url")) // Invalid URL
    }

    func testWeakPIN() {
        XCTAssertTrue(StringSanitizer.isWeakPIN("1111"))
        XCTAssertTrue(StringSanitizer.isWeakPIN("0000"))
        XCTAssertTrue(StringSanitizer.isWeakPIN("1234"))
        XCTAssertTrue(StringSanitizer.isWeakPIN("4321"))
        XCTAssertTrue(StringSanitizer.isWeakPIN("123")) // Too short
    }

    func testStrongPIN() {
        XCTAssertFalse(StringSanitizer.isWeakPIN("5839"))
        XCTAssertFalse(StringSanitizer.isWeakPIN("2741"))
        XCTAssertFalse(StringSanitizer.isWeakPIN("9182"))
    }
}

// MARK: - ScreenLock Tests (UIKit-only, limited on macOS)

#if canImport(UIKit)
import UIKit

final class ScreenLockTests: XCTestCase {

    func testDefaultState() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        XCTAssertFalse(lock.isEnabled)
        XCTAssertFalse(lock.isLocked)
        XCTAssertEqual(lock.timeout, .fifteenMinutes)
    }

    func testEnableDisable() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        lock.isEnabled = true
        XCTAssertTrue(lock.isEnabled)
        lock.isEnabled = false
        XCTAssertFalse(lock.isEnabled)
    }

    func testTimeout() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        lock.timeout = .oneMinute
        XCTAssertEqual(lock.timeout, .oneMinute)
        lock.timeout = .immediately
        XCTAssertEqual(lock.timeout, .immediately)
    }

    func testLockUnlock() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        lock.isEnabled = true

        var callbackReceived = false
        lock.onLockStateChanged = { locked in
            callbackReceived = true
        }

        lock.lock()
        XCTAssertTrue(lock.isLocked)
        XCTAssertTrue(callbackReceived)

        lock.unlock()
        XCTAssertFalse(lock.isLocked)
    }

    func testCheckShouldLockImmediate() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        lock.isEnabled = true
        lock.timeout = .immediately

        lock.checkShouldLock(backgroundedAt: Date().addingTimeInterval(-1))
        XCTAssertTrue(lock.isLocked)
    }

    func testCheckShouldLockNotExpired() {
        let defaults = UserDefaults(suiteName: "test.screenlock.\(UUID().uuidString)")!
        let lock = ScreenLock(defaults: defaults)
        lock.isEnabled = true
        lock.timeout = .oneHour

        lock.checkShouldLock(backgroundedAt: Date()) // Just now
        XCTAssertFalse(lock.isLocked)
    }

    func testTimeoutDisplayNames() {
        XCTAssertEqual(ScreenLock.Timeout.immediately.displayName, "Immediately")
        XCTAssertEqual(ScreenLock.Timeout.oneMinute.displayName, "1 minute")
        XCTAssertEqual(ScreenLock.Timeout.fifteenMinutes.displayName, "15 minutes")
    }
}

final class SecureTextFieldTests: XCTestCase {

    func testSecureTextFieldInit() {
        let field = SecureTextField(frame: .zero)
        XCTAssertTrue(field.isSecureTextEntry)
        XCTAssertEqual(field.autocorrectionType, .no)
        XCTAssertEqual(field.autocapitalizationType, .none)
        XCTAssertFalse(field.allowsPaste)
    }

    func testSecureTextViewInit() {
        let view = SecureTextView(frame: .zero)
        XCTAssertTrue(view.isSecureTextEntry)
        XCTAssertFalse(view.allowsPaste)
    }
}

final class ScreenshotBlockerTests: XCTestCase {

    func testCreateSecureOverlay() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let overlay = ScreenshotBlocker.createSecureOverlay(for: view)
        XCTAssertEqual(overlay.frame, view.bounds)
    }
}
#endif
