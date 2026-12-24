import Foundation
import FileSystem

/// Manages cache directory, key generation, TTL, and disk space checks.
///
/// `CachePolicy` is a value type that encapsulates the rules for where
/// cached video files live, how they are named, when they expire, and
/// how much space they are allowed to consume. It is deliberately kept
/// separate from `VideoCacheManager` so the policy can be unit-tested
/// without touching the filesystem.
///
/// ## Cache layout
///
/// ```
/// ~/Library/Caches/AppFactoryMedia/
/// ├── <url-hash>.meta          # JSON metadata (original URL, TTL, size)
/// └── <url-hash>.data          # Cached video data (or HLS playlist dir)
/// ```
///
/// The hash is a SHA-256 of the canonical URL string, truncated to 32 hex
/// characters. This keeps filenames short and avoids path-unsafe characters.
public struct CachePolicy: Sendable {
    // MARK: - Configuration

    /// Default cache directory name under the system caches directory.
    public static let defaultDirectoryName = "AppFactoryMedia"

    /// Default maximum cache size in bytes (1 GB).
    public static let defaultMaxSize: Int64 = 1_073_741_824

    /// Default time-to-live for cached items (7 days).
    public static let defaultTTL: TimeInterval = 7 * 24 * 60 * 60

    /// Maximum size of the cache in bytes.
    public let maxSize: Int64

    /// Time-to-live for cached items in seconds.
    public let ttl: TimeInterval

    /// The directory where cached files are stored.
    public let cacheDirectory: URL

    // MARK: - Init

    /// Creates a cache policy with the given configuration.
    ///
    /// - Parameters:
    ///   - cacheDirectory: Base directory for cached files. Defaults to
    ///     `~/Library/Caches/AppFactoryMedia/`.
    ///   - maxSize: Maximum total size of cached data in bytes. Defaults
    ///     to 1 GB.
    ///   - ttl: Time-to-live for cached items in seconds. Defaults to
    ///     7 days.
    public init(
        cacheDirectory: URL? = nil,
        maxSize: Int64 = CachePolicy.defaultMaxSize,
        ttl: TimeInterval = CachePolicy.defaultTTL
    ) {
        self.maxSize = maxSize
        self.ttl = ttl
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            let fm = FileManager.default
            let base = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? fm.temporaryDirectory
            self.cacheDirectory = base.appendingPathComponent(Self.defaultDirectoryName)
        }
    }

    // MARK: - Key generation

    /// Generates a cache key for the given URL.
    ///
    /// The key is a SHA-256 hash of the URL's absolute string, truncated
    /// to 32 hex characters. This produces a stable, path-safe identifier
    /// that can be used as a filename.
    ///
    /// - Parameter url: The URL to generate a key for.
    /// - Returns: A 32-character hex string.
    public func cacheKey(for url: URL) -> String {
        let canonical = url.absoluteString
        return sha256Hex(canonical).prefix(32).lowercased()
    }

    /// Returns the file URL where cached data for `url` should be stored.
    public func dataURL(for url: URL) -> URL {
        let key = cacheKey(for: url)
        let ext = url.pathExtension.isEmpty ? "data" : url.pathExtension
        return cacheDirectory.appendingPathComponent("\(key).\(ext)")
    }

    /// Returns the file URL where metadata for `url` should be stored.
    public func metaURL(for url: URL) -> URL {
        let key = cacheKey(for: url)
        return cacheDirectory.appendingPathComponent("\(key).meta")
    }

    // MARK: - TTL

    /// Returns `true` if the given date is still within the TTL window.
    public func isFresh(cachedAt date: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(date) < ttl
    }

    // MARK: - Disk space

    /// Returns the total size of all files in the cache directory.
    ///
    /// This walks the directory tree and sums up file sizes. It is
    /// relatively expensive and should not be called on every cache hit.
    public func currentCacheSize(fileManager: FileManager = .default) throws -> Int64 {
        guard fileManager.fileExists(atPath: cacheDirectory.path) else { return 0 }
        let contents = try fileManager.contentsOfDirectory(
            at: cacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        var total: Int64 = 0
        for url in contents {
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values.isDirectory == true {
                // Recurse into subdirectories (e.g. HLS playlist dirs).
                total += try directorySize(url: url, fileManager: fileManager)
            } else {
                total += Int64(values.fileSize ?? 0)
            }
        }
        return total
    }

    private func directorySize(url: URL, fileManager: FileManager) throws -> Int64 {
        let contents = try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        var total: Int64 = 0
        for child in contents {
            let values = try child.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values.isDirectory == true {
                total += try directorySize(url: child, fileManager: fileManager)
            } else {
                total += Int64(values.fileSize ?? 0)
            }
        }
        return total
    }

    // MARK: - SHA-256

    /// Computes a SHA-256 hex digest of the input string.
    ///
    /// Uses CommonCrypto via a minimal inline implementation to avoid
    /// importing a heavy dependency just for hashing. On Apple platforms
    /// this is backed by CC_SHA256.
    private func sha256Hex(_ input: String) -> String {
        guard let data = input.data(using: .utf8) else { return "" }
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes { buffer in
            _ = CC_SHA256(buffer.baseAddress, UInt32(data.count), &hash)
        }
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Cache metadata

/// Metadata stored alongside each cached video file.
///
/// The metadata is serialized as JSON and used to determine whether a
/// cached item is still fresh, what its original URL was, and how large
/// it is on disk.
public struct CacheMetadata: Codable, Equatable, Sendable {
    /// The original URL this cache entry was downloaded from.
    public let originalURL: URL

    /// When the cache entry was created.
    public let cachedAt: Date

    /// Size of the cached data in bytes.
    public let fileSize: Int64

    /// Whether this is an HLS playlist (directory of segments) vs a single file.
    public let isHLS: Bool

    public init(originalURL: URL, cachedAt: Date, fileSize: Int64, isHLS: Bool) {
        self.originalURL = originalURL
        self.cachedAt = cachedAt
        self.fileSize = fileSize
        self.isHLS = isHLS
    }
}

// MARK: - CommonCrypto bridge

import func CommonCrypto.CC_SHA256
import var CommonCrypto.CC_SHA256_DIGEST_LENGTH
