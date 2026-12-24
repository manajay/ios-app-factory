import XCTest
@testable import PlaybackProgress

final class PlaybackProgressStoreTests: XCTestCase {
    var database: MockDatabase!
    var store: PlaybackProgressStore!

    override func setUp() async throws {
        try await super.setUp()
        database = MockDatabase()
        store = PlaybackProgressStore(database: database)
    }

    // MARK: - Save / Load

    func testSaveAndLoad() async throws {
        try await store.save(videoID: "video-1", currentTime: 42.5, duration: 120.0)
        let loaded = try await store.load(videoID: "video-1")

        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.videoID, "video-1")
        XCTAssertEqual(loaded?.currentTime, 42.5)
        XCTAssertEqual(loaded?.duration, 120.0)
    }

    func testLoadReturnsNilForUnknownVideo() async throws {
        let loaded = try await store.load(videoID: "nonexistent")
        XCTAssertNil(loaded)
    }

    func testSaveOverwritesPreviousValue() async throws {
        try await store.save(videoID: "video-1", currentTime: 10, duration: 100)
        try await store.save(videoID: "video-1", currentTime: 50, duration: 100)

        let loaded = try await store.load(videoID: "video-1")
        XCTAssertEqual(loaded?.currentTime, 50)
    }

    func testSaveWithNilDuration() async throws {
        try await store.save(videoID: "live-stream", currentTime: 30, duration: nil)
        let loaded = try await store.load(videoID: "live-stream")

        XCTAssertNotNil(loaded)
        XCTAssertNil(loaded?.duration)
    }

    // MARK: - Delete

    func testDelete() async throws {
        try await store.save(videoID: "video-1", currentTime: 10, duration: 100)
        try await store.delete(videoID: "video-1")
        let loaded = try await store.load(videoID: "video-1")
        XCTAssertNil(loaded)
    }

    func testDeleteAll() async throws {
        try await store.save(videoID: "video-1", currentTime: 10, duration: 100)
        try await store.save(videoID: "video-2", currentTime: 20, duration: 200)
        try await store.deleteAll()

        let loaded1 = try await store.load(videoID: "video-1")
        let loaded2 = try await store.load(videoID: "video-2")
        XCTAssertNil(loaded1)
        XCTAssertNil(loaded2)
    }

    // MARK: - Cache

    func testCacheHitAvoidsDatabaseQuery() async throws {
        try await store.save(videoID: "video-1", currentTime: 10, duration: 100)

        // First load populates cache; second load should hit cache.
        _ = try await store.load(videoID: "video-1")
        let statementCountBefore = await database.getExecutedStatements().count
        _ = try await store.load(videoID: "video-1")
        let statementCountAfter = await database.getExecutedStatements().count

        // The second load should not have executed any new SQL.
        XCTAssertEqual(statementCountBefore, statementCountAfter)
    }
}
