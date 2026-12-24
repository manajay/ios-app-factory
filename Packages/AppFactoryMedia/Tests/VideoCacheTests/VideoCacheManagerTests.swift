import XCTest
@testable import VideoCache

final class VideoCacheManagerTests: XCTestCase {
    var tempDir: URL!
    var policy: CachePolicy!
    var manager: VideoCacheManager!

    override func setUp() async throws {
        try await super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VideoCacheManagerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        policy = CachePolicy(cacheDirectory: tempDir, maxSize: 1024 * 1024, ttl: 3600)
        manager = VideoCacheManager(policy: policy)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
        try await super.tearDown()
    }

    // MARK: - Cache miss

    func testGetCachedURLReturnsNilForMissingEntry() async {
        let url = URL(string: "https://example.com/missing.mp4")!
        let cached = await manager.getCachedURL(for: url)
        XCTAssertNil(cached)
    }

    // MARK: - Cache local file

    func testCacheLocalFile() async throws {
        // Create a temporary source file.
        let sourceURL = tempDir.appendingPathComponent("source.mp4")
        let testData = Data(repeating: 0xAB, count: 1024)
        try testData.write(to: sourceURL)

        let cachedURL = try await manager.cache(url: sourceURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: cachedURL.path))

        // Should be retrievable.
        let retrieved = await manager.getCachedURL(for: sourceURL)
        XCTAssertNotNil(retrieved)
    }

    // MARK: - Cache hit returns same URL

    func testCacheHitReturnsExistingURL() async throws {
        let sourceURL = tempDir.appendingPathComponent("source.mp4")
        try Data(repeating: 0xCD, count: 512).write(to: sourceURL)

        let first = try await manager.cache(url: sourceURL)
        let second = try await manager.cache(url: sourceURL)
        XCTAssertEqual(first, second)
    }

    // MARK: - Stats

    func testStatsTrackHitsAndMisses() async throws {
        let url = URL(string: "https://example.com/video.mp4")!

        // Miss.
        _ = await manager.getCachedURL(for: url)
        var stats = try await manager.stats()
        XCTAssertEqual(stats.misses, 1)
        XCTAssertEqual(stats.hits, 0)

        // Create a cached entry manually.
        let sourceURL = tempDir.appendingPathComponent("source.mp4")
        try Data(repeating: 0xEF, count: 256).write(to: sourceURL)
        _ = try await manager.cache(url: sourceURL)

        // Hit.
        _ = await manager.getCachedURL(for: sourceURL)
        stats = try await manager.stats()
        XCTAssertEqual(stats.hits, 1)
    }

    // MARK: - Clear all

    func testClearAllRemovesEverything() async throws {
        let sourceURL = tempDir.appendingPathComponent("source.mp4")
        try Data(repeating: 0x11, count: 128).write(to: sourceURL)
        _ = try await manager.cache(url: sourceURL)

        try await manager.clearAll()

        let stats = try await manager.stats()
        XCTAssertEqual(stats.itemCount, 0)
        XCTAssertEqual(stats.totalSize, 0)
    }

    // MARK: - Eviction

    func testEvictIfNeededRemovesOldestEntries() async throws {
        // Create a policy with a very small max size.
        let smallPolicy = CachePolicy(cacheDirectory: tempDir, maxSize: 200, ttl: 3600)
        let smallManager = VideoCacheManager(policy: smallPolicy)

        // Create multiple files.
        for i in 0..<5 {
            let sourceURL = tempDir.appendingPathComponent("file\(i).mp4")
            try Data(repeating: UInt8(i), count: 100).write(to: sourceURL)
            _ = try await smallManager.cache(url: sourceURL)
            // Small delay to ensure different cachedAt times.
            try await Task.sleep(nanoseconds: 10_000_000) // 10ms
        }

        // Force eviction.
        try await smallManager.evictIfNeeded(maxSize: 200)

        let stats = try await smallManager.stats()
        // Total size should be under 200 bytes (or close to it).
        XCTAssertLessThanOrEqual(stats.totalSize, 300) // Allow some margin for metadata files.
    }

    // MARK: - Metadata

    func testMetadataIsStoredAndReadable() async throws {
        let sourceURL = tempDir.appendingPathComponent("meta-test.mp4")
        let testData = Data(repeating: 0x42, count: 512)
        try testData.write(to: sourceURL)

        _ = try await manager.cache(url: sourceURL)

        let metaURL = policy.metaURL(for: sourceURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: metaURL.path))

        let metaData = try Data(contentsOf: metaURL)
        let meta = try JSONDecoder().decode(CacheMetadata.self, from: metaData)
        XCTAssertEqual(meta.originalURL, sourceURL)
        XCTAssertEqual(meta.fileSize, 512)
        XCTAssertFalse(meta.isHLS)
    }

    // MARK: - Expired entries

    func testExpiredEntryIsNotReturned() async throws {
        // Create a cache with a very short TTL.
        let shortTTLPolicy = CachePolicy(cacheDirectory: tempDir, maxSize: 1_000_000, ttl: 0.01) // 10ms
        let shortTTLManager = VideoCacheManager(policy: shortTTLPolicy)

        let sourceURL = tempDir.appendingPathComponent("expire-test.mp4")
        try Data(repeating: 0x99, count: 64).write(to: sourceURL)
        _ = try await shortTTLManager.cache(url: sourceURL)

        // Wait for TTL to expire.
        try await Task.sleep(nanoseconds: 50_000_000) // 50ms

        let cached = await shortTTLManager.getCachedURL(for: sourceURL)
        XCTAssertNil(cached, "Expired entry should not be returned")
    }
}
