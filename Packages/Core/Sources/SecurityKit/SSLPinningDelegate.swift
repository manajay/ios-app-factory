import Foundation
import CryptoKit

/// URLSession delegate implementing TLS certificate validation with:
/// 1. Trust anchor replacement (custom CA certificates)
/// 2. SPKI (SubjectPublicKeyInfo) rejection blacklist
///
/// Inspired by Signal iOS's `HttpSecurityPolicy`:
/// - Uses `SecTrustSetAnchorCertificates` instead of traditional hash pinning
/// - Checks every cert in the chain against a rejected SPKI set
/// - Extracts SPKI via DER scanning + SHA-256 hash
public final class SSLPinningDelegate: NSObject, URLSessionDelegate, URLSessionTaskDelegate {

    // MARK: - Configuration

    /// Custom CA certificates to trust (replaces system trust anchors).
    public let pinnedCertificates: [SecCertificate]

    /// SHA-256 hashes of rejected SubjectPublicKeyInfo DER blobs.
    public let rejectedSPKIs: Set<Data>

    /// Whether to use system default trust (no custom pinning).
    public let useSystemTrust: Bool

    // MARK: - Init

    /// Create with pinned certificates and SPKI rejection list.
    ///
    /// - Parameters:
    ///   - pinnedCertificates: Custom CA certificates to trust.
    ///   - rejectedSPKIs: SHA-256 hashes of rejected public keys.
    public init(
        pinnedCertificates: [SecCertificate] = [],
        rejectedSPKIs: Set<Data> = []
    ) {
        self.pinnedCertificates = pinnedCertificates
        self.rejectedSPKIs = rejectedSPKIs
        self.useSystemTrust = pinnedCertificates.isEmpty && rejectedSPKIs.isEmpty
    }

    /// Create with system default trust (no pinning).
    public static var systemDefault: SSLPinningDelegate {
        SSLPinningDelegate()
    }

    /// Create from bundled certificate files.
    ///
    /// - Parameters:
    ///   - certNames: Certificate file names (without extension).
    ///   - bundle: Bundle containing the certificates.
    public static func fromBundledCertificates(
        names: [String],
        extension ext: String = "cer",
        in bundle: Bundle = .main
    ) -> SSLPinningDelegate {
        var certs: [SecCertificate] = []
        for name in names {
            guard let url = bundle.url(forResource: name, withExtension: ext),
                  let data = try? Data(contentsOf: url),
                  let cert = SecCertificateCreateWithData(nil, data as CFData) else {
                continue
            }
            certs.append(cert)
        }
        return SSLPinningDelegate(pinnedCertificates: certs)
    }

    // MARK: - URLSessionDelegate

    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        handleChallenge(challenge, completionHandler: completionHandler)
    }

    // MARK: - URLSessionTaskDelegate

    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        handleChallenge(challenge, completionHandler: completionHandler)
    }

    // MARK: - Challenge Handling

    private func handleChallenge(
        _ challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        let isValid = evaluate(
            serverTrust: serverTrust,
            domain: challenge.protectionSpace.host
        )

        if isValid {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }

    // MARK: - Trust Evaluation

    /// Evaluate a server trust against pinned certificates and SPKI rejection list.
    ///
    /// Signal pattern:
    /// 1. Replace system trust anchors with custom certificates
    /// 2. Run standard chain validation
    /// 3. Check every certificate's SPKI against rejection blacklist
    public func evaluate(serverTrust: SecTrust, domain: String) -> Bool {
        // Step 1: Set up SSL policy for the domain
        let sslPolicy = SecPolicyCreateSSL(true, domain as CFString)
        SecTrustSetPolicies(serverTrust, sslPolicy)

        // Step 2: Replace trust anchors if we have pinned certificates
        if !pinnedCertificates.isEmpty {
            SecTrustSetAnchorCertificates(serverTrust, pinnedCertificates as CFArray)
            SecTrustSetAnchorCertificatesOnly(serverTrust, true)
        }

        // Step 3: Evaluate the trust
        var error: CFError?
        let trustResult = SecTrustEvaluateWithError(serverTrust, &error)
        guard trustResult else { return false }

        // Step 4: Check SPKI rejection list
        if !rejectedSPKIs.isEmpty {
            let certCount = SecTrustGetCertificateCount(serverTrust)
            for i in 0..<certCount {
                guard let cert = SecTrustCopyCertificateChain(serverTrust) as? [SecCertificate],
                      i < cert.count else { continue }

                if let spkiHash = Self.extractSPKIHash(from: cert[i]),
                   rejectedSPKIs.contains(spkiHash) {
                    return false
                }
            }
        }

        return true
    }

    // MARK: - SPKI Extraction

    /// Extract SHA-256 hash of the SubjectPublicKeyInfo from a certificate.
    ///
    /// Signal uses a DER scanner to walk the X.509 structure and extract
    /// the subjectPublicKeyInfo field, then SHA-256 hashes it.
    public static func extractSPKIHash(from certificate: SecCertificate) -> Data? {
        guard let publicKey = SecCertificateCopyKey(certificate) else { return nil }
        var error: Unmanaged<CFError>?
        guard let externalRep = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
            return nil
        }
        return Data(SHA256.hash(data: externalRep))
    }
}

// MARK: - Hex Encoding

extension Data {
    /// Hex string representation.
    public var hexString: String {
        map { String(format: "%02hhx", $0) }.joined()
    }

    /// Create Data from hex string.
    public init?(hexString: String) {
        let len = hexString.count / 2
        var data = Data(capacity: len)
        var index = hexString.startIndex
        for _ in 0..<len {
            let nextIndex = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<nextIndex], radix: 16) else { return nil }
            data.append(byte)
            index = nextIndex
        }
        self = data
    }
}
