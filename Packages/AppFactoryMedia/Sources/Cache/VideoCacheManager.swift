import Foundation
import FileSystem

/// Manages video caching with support for HLS streams and local files.
///
/// `VideoCacheManager` is an actor that serializes all cache operations.
/// It uses a `CachePolicy` to determine where files are stored, when they
/// expire, and how much space they are allowed to consume.
///
/// ## Caching strategies
///
/// - **Local files**: Stream-copied to the cache directory. The copy
///   happens in chunks so memory usage stays bounded even for large files.
/// - **HLS streams**: The master playlist is downloaded, rewritten to
///   point at locally cached segments, and each `.ts` segment is fetched
///   on demand. Segments are stored in a subdirectory named after the
///   playlist's cache key.
///
/// ## LRU eviction
///
/// When the total cache size exceeds `policy.maxSize`, the oldest entries
/// (by `cachedAt` date) are deleted until the cache is under the limit.
/// Eviction runs automatically after every successful cache write.
///
/// ## Thread safety
///
/// All public methods are `async` and run on the actor's executor. The
/// `CachePolicy` is a value type and can be read from any thread.
public actor VideoCacheManager {
    // MARK: - Types

    /// Statistics about the cache's current state.
    public struct CacheStats: Equatable, Sendable {
        /// Total number of cached items.
        public let itemCount: Int
        /// Total size of cached data in bytes.
        public let totalSize: Int64
        /// Number of cache hits since the manager was created.
        public let hits: Int
        /// Number of cache misses since the manager was created.
        public let misses: Int

        /// Hit rate as a fraction in `[0, 1]`. Returns `nil` if there
        /// have been no lookups.
        public var hitRate: Double? {
            let total = hits + misses
            guard total > 0 else { return nil }
            return Double(hits) / Double(total)
        }

        public init(itemCount: Int, totalSize: Int64, hits: Int, misses: Int) {
            self.itemCount = itemCount
            self.totalSize = totalSize
            self.hits = hits
            self.misses = misses
        }
    }

    /// Errors thrown by the cache manager.
    public enum CacheError: Error, Sendable, Equatable {
        /// The source URL could not be read.
        case sourceUnreadable(String)
        /// The cache directory could not be created.
        case directoryCreationFailed(String)
        /// The download was cancelled or interrupted.
        case interrupted
    }

    // MARK: - Properties

    private let policy: CachePolicy
    private let fileManager: FileManager
    private var hits = 0
    private var misses = 0

    // MARK: - Init

    /// Creates a cache manager with the given policy.
    ///
    /// - Parameters:
    ///   - policy: The cache policy to use. Defaults to a policy with
    ///     1 GB max size and 7-day TTL.
    ///   - fileManager: The file manager to use for file operations.
    ///     Defaults to `.default`.
    public init(
        policy: CachePolicy = CachePolicy(),
        fileManager: FileManager = .default
    ) {
        self.policy = policy
        self.fileManager = fileManager
    }

    // MARK: - Public API

    /// Returns the cached URL for `url`, or `nil` if no valid cache exists.
    ///
    /// A cache hit requires:
    /// 1. A data file exists on disk.
    /// 2. A metadata file exists and can be decoded.
    /// 3. The metadata's `cachedAt` is within the TTL window.
    ///
    /// - Parameter url: The original source URL.
    /// - Returns: The local file URL, or `nil` on a miss.
    public func getCachedURL(for url: URL) -> URL? {
        let dataURL = policy.dataURL(for: url)
        let metaURL = policy.metaURL(for: url)

        guard fileManager.fileExists(atPath: dataURL.path),
              fileManager.fileExists(atPath: metaURL.path) else {
            misses += 1
            return nil
        }

        guard let meta = loadMetadata(at: metaURL) else {
            misses += 1
            return nil
        }

        guard policy.isFresh(cachedAt: meta.cachedAt) else {
            // Expired — treat as a miss. The entry will be cleaned up
            // by the next eviction pass.
            misses += 1
            return nil
        }

        hits += 1
        return dataURL
    }

    /// Caches the video at `url` and returns the local file URL.
    ///
    /// If the video is already cached and still fresh, the existing
    /// cached URL is returned immediately without re-downloading.
    ///
    /// For HLS streams (URLs ending in `.m3u8`), the playlist and all
    /// referenced segments are downloaded. The returned URL points at
    /// the local rewritten playlist.
    ///
    /// For other URLs, the file is stream-copied to the cache directory
    /// in 256 KB chunks.
    ///
    /// - Parameters:
    ///   - url: The remote or local source URL.
    ///   - progress: Optional closure called with a value in `[0, 1]`
    ///     as the download progresses.
    /// - Returns: The local file URL of the cached video.
    /// - Throws: `CacheError` if the download fails.
    public func cache(url: URL, progress: ((Double) -> Void)? = nil) async throws -> URL {
        // Check for an existing valid cache first.
        if let existing = getCachedURL(for: url) {
            return existing
        }

        // Ensure the cache directory exists.
        try ensureCacheDirectory()

        let dataURL = policy.dataURL(for: url)
        let metaURL = policy.metaURL(for: url)

        // Decide whether this is an HLS stream.
        let isHLS = url.absoluteString.lowercased().contains(".m3u8")
            || url.pathExtension.lowercased() == "m3u8"

        let fileSize: Int64
        if isHLS {
            fileSize = try await cacheHLS(url: url, to: dataURL, progress: progress)
        } else {
            fileSize = try await cacheFile(url: url, to: dataURL, progress: progress)
        }

        // Write metadata.
        let meta = CacheMetadata(
            originalURL: url,
            cachedAt: Date(),
            fileSize: fileSize,
            isHLS: isHLS
        )
        try saveMetadata(meta, at: metaURL)

        // Run eviction if needed.
        try await evictIfNeeded(maxSize: policy.maxSize)

        return dataURL
    }

    /// Evicts the oldest cache entries until the total size is under `maxSize`.
    ///
    /// Entries are sorted by `cachedAt` ascending (oldest first) and
    /// deleted until the remaining total is ≤ `maxSize`.
    ///
    /// - Parameter maxSize: The target maximum size in bytes.
    public func evictIfNeeded(maxSize: Int64) async throws {
        let currentSize = try policy.currentCacheSize(fileManager: fileManager)
        guard currentSize > maxSize else { return }

        let entries = try loadAllMetadata()
        // Sort oldest first.
        let sorted = entries.sorted { $0.meta.cachedAt < $1.meta.cachedAt }

        var freed: Int64 = 0
        let target = currentSize - maxSize

        for entry in sorted {
            try? fileManager.removeItem(at: entry.dataURL)
            try? fileManager.removeItem(at: entry.metaURL)
            freed += entry.meta.fileSize
            if freed >= target { break }
        }
    }

    /// Removes all cached data and metadata.
    public func clearAll() async throws {
        guard fileManager.fileExists(atPath: policy.cacheDirectory.path) else { return }
        try fileManager.removeItem(at: policy.cacheDirectory)
        hits = 0
        misses = 0
    }

    /// Returns current cache statistics.
    public func stats() async throws -> CacheStats {
        let entries = try loadAllMetadata()
        let totalSize = entries.reduce(Int64(0)) { $0 + $1.meta.fileSize }
        return CacheStats(
            itemCount: entries.count,
            totalSize: totalSize,
            hits: hits,
            misses: misses
        )
    }

    // MARK: - Private: file caching

    private func cacheFile(url: URL, to destination: URL, progress: ((Double) -> Void)?) async throws -> Int64 {
        // For local file URLs, just copy.
        if url.isFileURL {
            try fileManager.copyItem(at: url, to: destination)
            let attrs = try fileManager.attributesOfItem(atPath: destination.path)
            return Int64(attrs[.size] as? UInt ?? 0)
        }

        // Remote file: stream-copy in chunks.
        let session = URLSession(configuration: .default)
        let (bytes, response) = try await session.bytes(from: url)

        let expectedLength = response.expectedContentLength
        let chunkSize = 256 * 1024 // 256 KB
        var buffer = Data(capacity: chunkSize)
        var written: Int64 = 0

        // Remove any existing file at destination.
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }

        // Create an empty file.
        fileManager.createFile(atPath: destination.path, contents: nil)
        let fileHandle = try FileHandle(forWritingTo: destination)
        defer { try? fileHandle.close() }

        for try await byte in bytes {
            buffer.append(byte)
            if buffer.count >= chunkSize {
                try fileHandle.write(contentsOf: buffer)
                written += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                if expectedLength > 0 {
                    progress?(Double(written) / Double(expectedLength))
                }
            }
        }

        // Flush remaining bytes.
        if !buffer.isEmpty {
            try fileHandle.write(contentsOf: buffer)
            written += Int64(buffer.count)
        }

        progress?(1.0)
        return written
    }

    // MARK: - Private: HLS caching

    private func cacheHLS(url: URL, to destination: URL, progress: ((Double) -> Void)?) async throws -> Int64 {
        // Download the master playlist.
        let session = URLSession(configuration: .default)
        let (playlistData, _) = try await session.data(from: url)
        guard var playlistString = String(data: playlistData, encoding: .utf8) else {
            throw CacheError.sourceUnreadable("Cannot decode HLS playlist")
        }

        // Create a directory for this HLS cache entry.
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

        let baseURL = url.deletingLastPathComponent()
        let lines = playlistString.components(separatedBy: .newlines)
        var segmentURLs: [URL] = []

        // Collect all segment URLs.
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
            if let segmentURL = URL(string: trimmed, relativeTo: baseURL) {
                segmentURLs.append(segmentURL.absoluteURL)
            }
        }

        // Download each segment.
        let totalSegments = segmentURLs.count
        var totalSize: Int64 = 0

        for (index, segmentURL) in segmentURLs.enumerated() {
            let segmentKey = policy.cacheKey(for: segmentURL)
            let ext = segmentURL.pathExtension.isEmpty ? "ts" : segmentURL.pathExtension
            let localSegmentName = "\(segmentKey).\(ext)"
            let localSegmentURL = destination.appendingPathComponent(localSegmentName)

            let (segmentData, _) = try await session.data(from: segmentURL)
            try segmentData.write(to: localSegmentURL)
            totalSize += Int64(segmentData.count)

            // Rewrite the playlist to point at the local segment.
            playlistString = playlistString.replacingOccurrences(
                of: segmentURL.lastPathComponent,
                with: localSegmentName
            )
            // Also handle relative paths.
            playlistString = playlistString.replacingOccurrences(
                of: trimmed(segmentURL),
                with: localSegmentName
            )

            progress?(Double(index + 1) / Double(max(totalSegments, 1)))
        }

        // Write the rewritten playlist.
        let playlistURL = destination.appendingPathComponent("playlist.m3u8")
        try playlistString.data(using: .utf8)?.write(to: playlistURL)

        return totalSize
    }

    private func trimmed(_ url: URL) -> String {
        url.lastPathComponent + (url.path.isEmpty ? "" : "") + url.relativePath
    }

    // MARK: - Private: metadata

    private func loadMetadata(at url: URL) -> CacheMetadata? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CacheMetadata.self, from: data)
    }

    private func saveMetadata(_ meta: CacheMetadata, at url: URL) throws {
        let data = try JSONEncoder().encode(meta)
        try data.write(to: url)
    }

    private struct CacheEntry {
        let dataURL: URL
        let metaURL: URL
        let meta: CacheMetadata
    }

    private func loadAllMetadata() throws -> [CacheEntry] {
        guard fileManager.fileExists(atPath: policy.cacheDirectory.path) else { return [] }
        let contents = try fileManager.contentsOfDirectory(
            at: policy.cacheDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        var entries: [CacheEntry] = []
        for url in contents where url.pathExtension == "meta" {
            guard let meta = loadMetadata(at: url) else { continue }
            let key = url.deletingPathExtension().lastPathComponent
            // Find the matching data file.
            let dataCandidates = contents.filter { candidate in
                candidate.pathExtension != "meta"
                    && candidate.deletingPathExtension().lastPathComponent == key
            }
            guard let dataURL = dataCandidates.first else { continue }
            entries.append(CacheEntry(dataURL: dataURL, metaURL: url, meta: meta))
        }
        return entries
    }

    private func ensureCacheDirectory() throws {
        guard !fileManager.fileExists(atPath: policy.cacheDirectory.path) else { return }
        do {
            try fileManager.createDirectory(
                at: policy.cacheDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            throw CacheError.directoryCreationFailed(error.localizedDescription)
        }
    }
}
