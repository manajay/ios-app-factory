import Foundation
import CryptoKit
import Networking

/// Signs network requests with RSA/HMAC and anti-replay parameters.
///
/// Inspired by Chinese banking app security:
/// - RSA or HMAC-SHA256 signature of sorted parameters
/// - Timestamp + nonce for replay prevention
/// - Signature placed in X-Signature header
/// - Gateway validates within acceptable time window
///
/// Usage:
/// ```swift
/// let signer = RequestSigner(mode: .hmac(secretKey: key))
/// let signedRequest = try signer.sign(originalRequest)
/// // Headers added: X-Timestamp, X-Nonce, X-Signature
/// ```
public final class RequestSigner: NetworkInterceptor {

    // MARK: - Types

    public enum SignMode {
        case hmac(secretKey: Data)
        case rsa(privateKey: SecKey)
    }

    public enum SignError: Error, Equatable {
        case signingFailed
        case invalidKey
        case timestampExpired
    }

    // MARK: - Properties

    private let mode: SignMode

    /// Maximum allowed clock skew for timestamp validation (seconds).
    public var maxClockSkew: TimeInterval = 300 // 5 minutes

    /// Header names.
    public var timestampHeader = "X-Timestamp"
    public var nonceHeader = "X-Nonce"
    public var signatureHeader = "X-Signature"

    // MARK: - Init

    public init(mode: SignMode) {
        self.mode = mode
    }

    // MARK: - NetworkInterceptor

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        try sign(request)
    }

    // MARK: - Signing

    /// Sign a request with timestamp, nonce, and signature.
    public func sign(_ request: URLRequest) throws -> URLRequest {
        var request = request

        // 1. Timestamp
        let timestamp = String(Int(Date().timeIntervalSince1970))
        request.setValue(timestamp, forHTTPHeaderField: timestampHeader)

        // 2. Nonce (unique per request)
        let nonce = UUID().uuidString
        request.setValue(nonce, forHTTPHeaderField: nonceHeader)

        // 3. Build signature string: sorted parameters
        let signatureBase = buildSignatureBase(
            request: request,
            timestamp: timestamp,
            nonce: nonce
        )

        // 4. Compute signature
        let signature = try computeSignature(for: signatureBase)
        request.setValue(signature, forHTTPHeaderField: signatureHeader)

        return request
    }

    /// Verify a received request's signature.
    public func verify(request: URLRequest) throws -> Bool {
        guard let timestamp = request.value(forHTTPHeaderField: timestampHeader),
              let nonce = request.value(forHTTPHeaderField: nonceHeader),
              let signature = request.value(forHTTPHeaderField: signatureHeader) else {
            return false
        }

        // Check timestamp freshness
        guard let timestampInterval = Double(timestamp) else { return false }
        let requestDate = Date(timeIntervalSince1970: timestampInterval)
        let now = Date()
        guard abs(now.timeIntervalSince(requestDate)) <= maxClockSkew else {
            throw SignError.timestampExpired
        }

        // Recompute and compare
        let signatureBase = buildSignatureBase(
            request: request,
            timestamp: timestamp,
            nonce: nonce
        )
        let expectedSignature = try computeSignature(for: signatureBase)
        return signature == expectedSignature
    }

    // MARK: - Internal

    /// Build the string to sign from request components.
    ///
    /// Banking pattern: sort all parameters alphabetically, concatenate with separators.
    private func buildSignatureBase(request: URLRequest, timestamp: String, nonce: String) -> String {
        var params: [(String, String)] = []

        // Method
        params.append(("method", request.httpMethod ?? "GET"))

        // Path
        if let path = request.url?.path {
            params.append(("path", path))
        }

        // Timestamp and nonce
        params.append(("timestamp", timestamp))
        params.append(("nonce", nonce))

        // Query parameters
        if let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false),
           let queryItems = components.queryItems {
            for item in queryItems {
                params.append((item.name, item.value ?? ""))
            }
        }

        // Body hash (for POST requests)
        if let body = request.httpBody {
            let bodyHash = CryptoProvider.sha256(body).hexString
            params.append(("body_hash", bodyHash))
        }

        // Sort alphabetically by key
        params.sort { $0.0 < $1.0 }

        // Concatenate: key=value&key=value
        return params.map { "\($0)=\($1)" }.joined(separator: "&")
    }

    /// Compute the cryptographic signature.
    private func computeSignature(for data: String) throws -> String {
        let dataBytes = Data(data.utf8)

        switch mode {
        case .hmac(let key):
            let mac = CryptoProvider.hmacSHA256(data: dataBytes, key: key)
            return mac.base64EncodedString()

        case .rsa(let privateKey):
            guard let signature = try? SecKeyCreateSignature(
                privateKey,
                .ecdsaSignatureMessageX962SHA256,
                dataBytes as CFData,
                nil
            ) else {
                throw SignError.signingFailed
            }
            return (signature as Data).base64EncodedString()
        }
    }
}

// MARK: - Data Hex Extension

extension Data {
    /// Base64 URL-safe encoding (no padding).
    var base64URLEncodedString: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
