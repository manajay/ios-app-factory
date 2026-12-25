import Foundation
import CommonCrypto

/// Content-addressed file store with reference counting.
///
/// Files are stored by their content hash (MD5), not by their original name.
/// This enables automatic deduplication — if two different URLs point to the
/// same content, only one copy is stored.
///
/// Reference counting tracks how many resources point to the same content.
/// A file is only deleted when its reference count reaches zero.
///
/// ```swift
/// let store = ContentAddressedStore(rootDirectory: cacheDir)
///
/// // Store a file — returns its content hash
/// let hash = try await store.store(from: downloadedURL)
///
/// // Retrieve by hash — works even if you don't know the original URL
/// let localURL = try store.retrieve(hash: hash)
///
/// // Reference counting
/// store.addReference(hash: hash)   // ref count: 2
/// store.removeReference(hash: hash) // ref count: 1
/// store.removeReference(hash: hash) // ref count: 0 → file deleted
/// ```
public final class ContentAddressedStore: @unchecked Sendable {

    private let rootDirectory: URL
    private let lock = NSLock()

    // MARK: - Init

    /// - Parameter rootDirectory: Directory where content-addressed files are stored.
    ///   Files live in `rootDirectory/contents/`, metadata in `rootDirectory/refs/`.
    public init(rootDirectory: URL) {
        self.rootDirectory = rootDirectory
        try? FileManager.default.createDirectory(
            at: contentsDirectory, withIntermediateDirectories: true
        )
        try? FileManager.default.createDirectory(
            at: refsDirectory, withIntermediateDirectories: true
        )
    }

    // MARK: - Directories

    private var contentsDirectory: URL {
        rootDirectory.appendingPathComponent("contents")
    }

    private var refsDirectory: URL {
        rootDirectory.appendingPathComponent("refs")
    }

    // MARK: - Public API

    /// Store a file by its content hash. The file is moved (not copied)
    /// to the content-addressed location.
    ///
    /// - Parameter sourceURL: Path to the file to store.
    /// - Returns: The content hash (MD5) of the stored file.
    @discardableResult
    public func store(from sourceURL: URL) throws -> String {
        let hash = try computeHash(of: sourceURL)
        let destURL = fileURL(forHash: hash)

        // If the file already exists, just add a reference.
        if FileManager.default.fileExists(atPath: destURL.path) {
            addReference(hash: hash)
            try? FileManager.default.removeItem(at: sourceURL)
            return hash
        }

        // Move the file to the content-addressed location.
        try FileManager.default.createDirectory(
            at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try FileManager.default.moveItem(at: sourceURL, to: destURL)

        // Write initial reference count.
        writeRefCount(hash: hash, count: 1)

        return hash
    }

    /// Copy a file into the store (non-destructive — source is kept).
    @discardableResult
    public func copy(from sourceURL: URL) throws -> String {
        let hash = try computeHash(of: sourceURL)
        let destURL = fileURL(forHash: hash)

        if FileManager.default.fileExists(atPath: destURL.path) {
            addReference(hash: hash)
            return hash
        }

        // Ensure parent directory exists.
        try FileManager.default.createDirectory(
            at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(at: sourceURL, to: destURL)
        writeRefCount(hash: hash, count: 1)

        return hash
    }

    /// Retrieve the local URL for a content hash.
    /// Returns nil if the content is not stored.
    public func retrieve(hash: String) -> URL? {
        let url = fileURL(forHash: hash)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Check if content exists in the store.
    public func contains(hash: String) -> Bool {
        FileManager.default.fileExists(atPath: fileURL(forHash: hash).path)
    }

    /// Get the reference count for a hash.
    public func referenceCount(hash: String) -> Int {
        readRefCount(hash: hash)
    }

    /// Add a reference to existing content. Increments the ref count.
    public func addReference(hash: String) {
        lock.lock()
        defer { lock.unlock() }
        let current = readRefCount(hash: hash)
        writeRefCount(hash: hash, count: current + 1)
    }

    /// Remove a reference. When the count reaches zero, the file is deleted.
    public func removeReference(hash: String) {
        lock.lock()
        defer { lock.unlock() }
        let current = readRefCount(hash: hash)
        let newCount = max(current - 1, 0)

        if newCount == 0 {
            // Delete the file.
            try? FileManager.default.removeItem(at: fileURL(forHash: hash))
            try? FileManager.default.removeItem(at: refURL(forHash: hash))
        } else {
            writeRefCount(hash: hash, count: newCount)
        }
    }

    /// Total number of unique content entries.
    public var entryCount: Int {
        guard let enumerator = FileManager.default.enumerator(
            at: contentsDirectory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return 0 }
        return enumerator.lazy.filter { ($0 as? URL)?.hasDirectoryPath == false }.count
    }

    /// Total size of all stored content in bytes.
    public var totalSize: Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: contentsDirectory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            total += Int64(size)
        }
        return total
    }

    /// Delete all content and references.
    public func removeAll() throws {
        try? FileManager.default.removeItem(at: contentsDirectory)
        try? FileManager.default.removeItem(at: refsDirectory)
        try? FileManager.default.createDirectory(at: contentsDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: refsDirectory, withIntermediateDirectories: true)
    }

    // MARK: - File Paths

    /// Local file URL for a content hash.
    public func fileURL(forHash hash: String) -> URL {
        // Use first 2 chars as subdirectory for sharding.
        let prefix = String(hash.prefix(2))
        return contentsDirectory
            .appendingPathComponent(prefix)
            .appendingPathComponent(hash)
    }

    // MARK: - Private

    private func refURL(forHash hash: String) -> URL {
        refsDirectory.appendingPathComponent(hash + ".ref")
    }

    private func readRefCount(hash: String) -> Int {
        guard let data = try? Data(contentsOf: refURL(forHash: hash)),
              let str = String(data: data, encoding: .utf8),
              let count = Int(str) else {
            return 0
        }
        return count
    }

    private func writeRefCount(hash: String, count: Int) {
        let url = refURL(forHash: hash)
        // Ensure parent directory exists.
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? "\(count)".data(using: .utf8)?.write(to: url)
    }

    private func computeHash(of fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL)
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        data.withUnsafeBytes { buffer in
            _ = CC_MD5(buffer.baseAddress, CC_LONG(data.count), &digest)
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
