import Foundation
import SecurityKit
import Networking

/// Security service — wires together SSL pinning, request signing, and device integrity.
///
/// Demonstrates how banking apps layer multiple security mechanisms:
/// - SSLPinningDelegate: prevents MITM attacks on URLSession
/// - RequestSigner: signs every API request with HMAC/RSA
/// - JailbreakDetector: blocks or degrades on compromised devices
final class SecurityService {

    /// SSL pinning delegate for URLSession configuration.
    let sslPinningDelegate: SSLPinningDelegate

    /// Request signer that adds cryptographic signatures to every request.
    let requestSigner: RequestSigner

    /// Whether the device passed integrity checks.
    let isDeviceTrusted: Bool

    init() {
        // SSL pinning — use bundled certificates or system trust + SPKI pinning
        self.sslPinningDelegate = SSLPinningDelegate.fromBundledCertificates(
            names: ["bank-ca"], extension: "cer"
        )

        // Request signing — HMAC-SHA256 with shared secret
        // In production, the secret comes from Keychain after device registration
        let secretKey = "banking-hmac-secret".data(using: .utf8) ?? Data()
        self.requestSigner = RequestSigner(mode: .hmac(secretKey: secretKey))

        // Device trust — check jailbreak status
        let detection = JailbreakDetector.detect()
        self.isDeviceTrusted = !detection.isJailbroken

        // Log device fingerprint for server-side binding
        let fingerprint = DeviceFingerprint.hash()
        print("[SecurityService] Device: \(fingerprint.prefix(16))..., trusted: \(isDeviceTrusted)")
    }

    /// Creates a URLSession configured with SSL pinning.
    func createSecureSession() -> URLSession {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        return URLSession(
            configuration: config,
            delegate: sslPinningDelegate,
            delegateQueue: nil
        )
    }

    /// Returns the RequestSigner as a NetworkInterceptor for APIClient pipeline.
    var signingInterceptor: NetworkInterceptor {
        return requestSigner
    }
}
