import Foundation
import CryptoKit

/// Provides AES-256-GCM encryption/decryption and HMAC-SHA256.
///
/// Inspired by Signal iOS's layered encryption:
/// - Each file gets its own 64-byte key (32 AES + 32 HMAC)
/// - Keys are stored inside the encrypted database, not Keychain
/// - File format: [IV][ciphertext][HMAC]
public enum CryptoProvider {

    // MARK: - Errors

    public enum CryptoError: Error, Equatable {
        case encryptionFailed
        case decryptionFailed
        case authenticationFailed
        case invalidKeyLength
        case invalidData
    }

    // MARK: - Constants

    /// AES-256 key length in bytes.
    public static let aesKeyLength = 32
    /// HMAC-SHA256 key length in bytes.
    public static let hmacKeyLength = 32
    /// Combined key material length (AES + HMAC).
    public static let combinedKeyLength = aesKeyLength + hmacKeyLength
    /// AES-GCM nonce length in bytes.
    public static let nonceLength = 12

    // MARK: - Key Generation

    /// Generate cryptographically random bytes.
    public static func randomBytes(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return Data(bytes)
    }

    /// Generate a combined key (AES-256 + HMAC-SHA256) for file encryption.
    ///
    /// Signal pattern: 64 bytes = 32 (AES key) + 32 (HMAC key)
    public static func generateFileKey() -> Data {
        randomBytes(count: combinedKeyLength)
    }

    /// Split a combined key into AES and HMAC components.
    public static func splitKey(_ combined: Data) -> (aesKey: Data, hmacKey: Data)? {
        guard combined.count == combinedKeyLength else { return nil }
        let aesKey = combined.prefix(aesKeyLength)
        let hmacKey = combined.suffix(hmacKeyLength)
        return (Data(aesKey), Data(hmacKey))
    }

    // MARK: - AES-256-GCM

    /// Encrypt data with AES-256-GCM.
    ///
    /// - Parameters:
    ///   - data: Plaintext data to encrypt.
    ///   - key: 32-byte AES key.
    /// - Returns: Nonce (12 bytes) + ciphertext + authentication tag.
    public static func encryptAESGCM(data: Data, key: Data) throws -> Data {
        guard key.count == aesKeyLength else { throw CryptoError.invalidKeyLength }

        let symmetricKey = SymmetricKey(data: key)
        let nonce = try AES.GCM.Nonce(data: randomBytes(count: nonceLength))

        do {
            let sealedBox = try AES.GCM.seal(data, using: symmetricKey, nonce: nonce)
            guard let combined = sealedBox.combined else { throw CryptoError.encryptionFailed }
            return combined  // [nonce][ciphertext][tag]
        } catch let error as CryptoError {
            throw error
        } catch {
            throw CryptoError.encryptionFailed
        }
    }

    /// Decrypt AES-256-GCM data.
    ///
    /// - Parameters:
    ///   - sealedData: Nonce + ciphertext + authentication tag.
    ///   - key: 32-byte AES key.
    /// - Returns: Decrypted plaintext data.
    public static func decryptAESGCM(sealedData: Data, key: Data) throws -> Data {
        guard key.count == aesKeyLength else { throw CryptoError.invalidKeyLength }
        guard sealedData.count > nonceLength else { throw CryptoError.invalidData }

        let symmetricKey = SymmetricKey(data: key)

        do {
            let sealedBox = try AES.GCM.SealedBox(combined: sealedData)
            return try AES.GCM.open(sealedBox, using: symmetricKey)
        } catch CryptoKitError.authenticationFailure {
            throw CryptoError.authenticationFailed
        } catch let error as CryptoError {
            throw error
        } catch {
            throw CryptoError.decryptionFailed
        }
    }

    // MARK: - HMAC-SHA256

    /// Compute HMAC-SHA256 authentication code.
    ///
    /// - Parameters:
    ///   - data: Data to authenticate.
    ///   - key: 32-byte HMAC key.
    /// - Returns: 32-byte HMAC.
    public static func hmacSHA256(data: Data, key: Data) -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let mac = HMAC<SHA256>.authenticationCode(for: data, using: symmetricKey)
        return Data(mac)
    }

    /// Verify HMAC-SHA256 authentication code.
    ///
    /// - Parameters:
    ///   - data: Original data.
    ///   - key: 32-byte HMAC key.
    ///   - expectedMAC: Expected 32-byte HMAC.
    /// - Returns: True if the MAC matches.
    public static func verifyHMAC(data: Data, key: Data, expectedMAC: Data) -> Bool {
        let computed = hmacSHA256(data: data, key: key)
        return computed == expectedMAC
    }

    // MARK: - SHA-256

    /// Compute SHA-256 hash.
    public static func sha256(_ data: Data) -> Data {
        let digest = SHA256.hash(data: data)
        return Data(digest)
    }

    /// Compute SHA-256 hash of a string.
    public static func sha256(_ string: String) -> Data {
        sha256(Data(string.utf8))
    }

    // MARK: - File Encryption (Signal Pattern)

    /// Encrypt data with the Signal layered pattern:
    /// [nonce + ciphertext + AES-GCM tag][HMAC]
    ///
    /// - Parameters:
    ///   - data: Plaintext data.
    ///   - fileKey: 64-byte combined key (32 AES + 32 HMAC).
    /// - Returns: Encrypted data with authentication.
    public static func encryptFile(data: Data, fileKey: Data) throws -> Data {
        guard let (aesKey, hmacKey) = splitKey(fileKey) else {
            throw CryptoError.invalidKeyLength
        }

        let encrypted = try encryptAESGCM(data: data, key: aesKey)
        let hmac = hmacSHA256(data: encrypted, key: hmacKey)

        return encrypted + hmac  // [nonce][ciphertext][tag][hmac]
    }

    /// Decrypt Signal-pattern encrypted file data.
    ///
    /// - Parameters:
    ///   - sealedData: [nonce + ciphertext + AES-GCM tag][HMAC]
    ///   - fileKey: 64-byte combined key.
    /// - Returns: Decrypted plaintext.
    public static func decryptFile(sealedData: Data, fileKey: Data) throws -> Data {
        guard let (aesKey, hmacKey) = splitKey(fileKey) else {
            throw CryptoError.invalidKeyLength
        }
        // HMAC is last 32 bytes
        let hmacSize = 32
        guard sealedData.count > hmacSize else { throw CryptoError.invalidData }

        let encrypted = sealedData.dropLast(hmacSize)
        let receivedHMAC = sealedData.suffix(hmacSize)

        // Verify HMAC first (authenticate-then-decrypt)
        guard verifyHMAC(data: Data(encrypted), key: hmacKey, expectedMAC: Data(receivedHMAC)) else {
            throw CryptoError.authenticationFailed
        }

        return try decryptAESGCM(sealedData: Data(encrypted), key: aesKey)
    }
}
