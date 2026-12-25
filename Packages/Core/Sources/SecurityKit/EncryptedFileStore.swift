import Foundation

/// File-level encryption store using per-file keys.
///
/// Inspired by Signal iOS's attachment encryption:
/// - Each file gets its own 64-byte key (32 AES + 32 HMAC)
/// - Keys are stored inside the encrypted database (or Keychain for standalone use)
/// - File format: [nonce][ciphertext][AES-GCM tag][HMAC-SHA256]
///
/// This provides defense-in-depth: even if the database key is compromised,
/// each file has its own independent encryption layer.
public final class EncryptedFileStore {

    // MARK: - Errors

    public enum FileStoreError: Error, Equatable {
        case encryptionFailed
        case decryptionFailed
        case keyNotFound
        case fileNotFound
        case ioError(String)
    }

    // MARK: - Properties

    /// Directory where encrypted files are stored.
    public let directoryURL: URL

    /// Directory where file encryption keys are stored.
    public let keyDirectoryURL: URL

    // MARK: - Init

    /// - Parameters:
    ///   - directoryURL: Where encrypted files are stored.
    ///   - keyDirectoryURL: Where file keys are stored. Defaults to `directoryURL/.keys`.
    public init(directoryURL: URL, keyDirectoryURL: URL? = nil) {
        self.directoryURL = directoryURL
        self.keyDirectoryURL = keyDirectoryURL ?? directoryURL.appendingPathComponent(".keys")
    }

    // MARK: - Save

    /// Encrypt and save data to disk.
    ///
    /// - Parameters:
    ///   - data: Plaintext data to encrypt.
    ///   - filename: File name for the encrypted file.
    ///   - keyID: Optional key identifier. If nil, a new key is generated.
    /// - Returns: The key ID used for encryption.
    public func save(data: Data, as filename: String, keyID: String? = nil) throws -> String {
        try ensureDirectories()

        // Generate or reuse file key
        let resolvedKeyID = keyID ?? UUID().uuidString
        let fileKey = try loadOrCreateKey(for: resolvedKeyID)

        // Encrypt with Signal's layered pattern
        let encrypted = try CryptoProvider.encryptFile(data: data, fileKey: fileKey)

        // Write encrypted file
        let fileURL = directoryURL.appendingPathComponent(filename)
        do {
            try encrypted.write(to: fileURL, options: .completeFileProtection)
        } catch {
            throw FileStoreError.ioError("Failed to write encrypted file: \(error)")
        }

        return resolvedKeyID
    }

    // MARK: - Load

    /// Load and decrypt a file from disk.
    ///
    /// - Parameters:
    ///   - filename: File name of the encrypted file.
    ///   - keyID: Key identifier used during save.
    /// - Returns: Decrypted plaintext data.
    public func load(filename: String, keyID: String) throws -> Data {
        let fileURL = directoryURL.appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw FileStoreError.fileNotFound
        }

        let encrypted: Data
        do {
            encrypted = try Data(contentsOf: fileURL)
        } catch {
            throw FileStoreError.ioError("Failed to read file: \(error)")
        }

        let fileKey = try loadKey(for: keyID)
        do {
            return try CryptoProvider.decryptFile(sealedData: encrypted, fileKey: fileKey)
        } catch {
            throw FileStoreError.decryptionFailed
        }
    }

    // MARK: - Delete

    /// Delete an encrypted file and its key.
    public func delete(filename: String, keyID: String) throws {
        let fileURL = directoryURL.appendingPathComponent(filename)
        let keyURL = keyDirectoryURL.appendingPathComponent(keyID)

        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: keyURL)
    }

    /// Check if a file exists.
    public func fileExists(_ filename: String) -> Bool {
        FileManager.default.fileExists(atPath: directoryURL.appendingPathComponent(filename).path)
    }

    // MARK: - Key Management

    private func loadOrCreateKey(for keyID: String) throws -> Data {
        let keyURL = keyDirectoryURL.appendingPathComponent(keyID)

        // Try to load existing key
        if let existingKey = try? Data(contentsOf: keyURL),
           existingKey.count == CryptoProvider.combinedKeyLength {
            return existingKey
        }

        // Generate new key
        let newKey = CryptoProvider.generateFileKey()
        try newKey.write(to: keyURL, options: .completeFileProtection)
        return newKey
    }

    private func loadKey(for keyID: String) throws -> Data {
        let keyURL = keyDirectoryURL.appendingPathComponent(keyID)
        guard FileManager.default.fileExists(atPath: keyURL.path) else {
            throw FileStoreError.keyNotFound
        }
        let data = try Data(contentsOf: keyURL)
        guard data.count == CryptoProvider.combinedKeyLength else {
            throw FileStoreError.keyNotFound
        }
        return data
    }

    // MARK: - Directory Setup

    private func ensureDirectories() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: directoryURL.path) {
            try fm.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        if !fm.fileExists(atPath: keyDirectoryURL.path) {
            try fm.createDirectory(at: keyDirectoryURL, withIntermediateDirectories: true)
        }
    }
}
