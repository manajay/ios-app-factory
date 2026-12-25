import XCTest
@testable import VideoCache

final class CachePolicyTests: XCTestCase {
    // MARK: - Cache key

    func testCacheKeyIsDeterministic() {
        let policy = CachePolicy()
        let url = URL(string: "https://example.com/video.mp4")!
        let key1 = policy.cacheKey(for: url)
        let key2 = policy.cacheKey(for: url)
        XCTAssertEqual(key1, key2)
        XCTAssertEqual(key1.count, 32)
    }

    func testCacheKeyDiffersForDifferentURLs() {
        let policy = CachePolicy()
        let url1 = URL(string: "https://example.com/video1.mp4")!
        let url2 = URL(string: "https://example.com/video2.mp4")!
        XCTAssertNotEqual(policy.cacheKey(for: url1), policy.cacheKey(for: url2))
    }

    func testCacheKeyIsPathSafe() {
        let policy = CachePolicy()
        let url = URL(string: "https://example.com/path/with spaces/and%20stuff/video.mp4?q=1&r=2")!
        let key = policy.cacheKey(for: url)
        // Should only contain hex characters.
        XCTAssertTrue(key.allSatisfy { $0.isHexDigit })
    }

    // MARK: - URLs

    func testDataURLUsesCacheDirectory() {
        let dir = URL(fileURLWithPath: "/tmp/test-cache")
        let policy = CachePolicy(cacheDirectory: dir)
        let url = URL(string: "https://example.com/video.mp4")!
        let dataURL = policy.dataURL(for: url)
        XCTAssertTrue(dataURL.path.hasPrefix("/tmp/test-cache/"))
        XCTAssertTrue(dataURL.pathExtension == "mp4")
    }

    func testMetaURLHasMetaExtension() {
        let dir = URL(fileURLWithPath: "/tmp/test-cache")
        let policy = CachePolicy(cacheDirectory: dir)
        let url = URL(string: "https://example.com/video.mp4")!
        let metaURL = policy.metaURL(for: url)
        XCTAssertEqual(metaURL.pathExtension, "meta")
    }

    // MARK: - TTL

    func testFreshEntryIsWithinTTL() {
        let policy = CachePolicy(ttl: 60) // 60 seconds
        let now = Date()
        let cachedAt = now.addingTimeInterval(-30) // 30 seconds ago
        XCTAssertTrue(policy.isFresh(cachedAt: cachedAt, now: now))
    }

    func testExpiredEntryIsOutsideTTL() {
        let policy = CachePolicy(ttl: 60)
        let now = Date()
        let cachedAt = now.addingTimeInterval(-120) // 2 minutes ago
        XCTAssertFalse(policy.isFresh(cachedAt: cachedAt, now: now))
    }

    func testDefaultTTLIs7Days() {
        let policy = CachePolicy()
        let now = Date()
        let cachedAt = now.addingTimeInterval(-6 * 24 * 60 * 60) // 6 days ago
        XCTAssertTrue(policy.isFresh(cachedAt: cachedAt, now: now))

        let oldCachedAt = now.addingTimeInterval(-8 * 24 * 60 * 60) // 8 days ago
        XCTAssertFalse(policy.isFresh(cachedAt: oldCachedAt, now: now))
    }

    // MARK: - Defaults

    func testDefaultMaxSizeIs1GB() {
        let policy = CachePolicy()
        XCTAssertEqual(policy.maxSize, 1_073_741_824)
    }

    func testDefaultCacheDirectoryIsUnderCaches() {
        let policy = CachePolicy()
        XCTAssertTrue(policy.cacheDirectory.path.contains("Caches"))
        XCTAssertTrue(policy.cacheDirectory.path.contains("AppFactoryMedia"))
    }
}
