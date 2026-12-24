import XCTest
import MessageBus
@testable import PlaybackSync
@testable import PlaybackProgress

final class PlaybackSyncManagerTests: XCTestCase {
    var messageBus: MessageBus!
    var syncManager: PlaybackSyncManager!

    override func setUp() async throws {
        try await super.setUp()
        messageBus = MessageBus()
        syncManager = PlaybackSyncManager(messageBus: messageBus)
        // Give the async subscription time to register.
        try await Task.sleep(nanoseconds: 50_000_000) // 50ms
    }

    // MARK: - Start / stop syncing

    func testStartSyncingAddsVideoID() async {
        syncManager.startSyncing(videoID: "video-1")
        let watched = syncManager.watchedVideos
        XCTAssertTrue(watched.contains("video-1"))
    }

    func testStopSyncingRemovesVideoID() async {
        syncManager.startSyncing(videoID: "video-1")
        syncManager.stopSyncing(videoID: "video-1")
        let watched = syncManager.watchedVideos
        XCTAssertFalse(watched.contains("video-1"))
    }

    func testMultipleVideosCanBeWatched() async {
        syncManager.startSyncing(videoID: "video-1")
        syncManager.startSyncing(videoID: "video-2")
        let watched = syncManager.watchedVideos
        XCTAssertEqual(watched.count, 2)
        XCTAssertTrue(watched.contains("video-1"))
        XCTAssertTrue(watched.contains("video-2"))
    }

    // MARK: - Progress change handler

    func testHandlerIsCalledForWatchedVideo() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let expectation = XCTestExpectation(description: "Handler called")
        let receivedVideoID = LockIsolated<String?>(nil)
        let receivedProgress = LockIsolated<Double?>(nil)

        let disposable = syncManager.onProgressChanged { videoID, progress in
            receivedVideoID.value = videoID
            receivedProgress.value = progress
            expectation.fulfill()
        }

        // Publish a progress change.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 30.0,
            duration: 120.0,
            timestamp: Date()
        ))

        await fulfillment(of: [expectation], timeout: 1.0)
        XCTAssertEqual(receivedVideoID.value, "video-1")
        XCTAssertEqual(receivedProgress.value ?? -1, 0.25, accuracy: 0.001)

        disposable.dispose()
    }

    func testHandlerIsNotCalledForUnwatchedVideo() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let callCount = LockIsolated<Int>(0)
        let disposable = syncManager.onProgressChanged { _, _ in
            callCount.value += 1
        }

        // Publish for a different video.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-2",
            currentTime: 30.0,
            duration: 120.0,
            timestamp: Date()
        ))

        // Give the message bus time to deliver.
        try await Task.sleep(nanoseconds: 100_000_000) // 100ms
        XCTAssertEqual(callCount.value, 0, "Handler should not be called for unwatched video")

        disposable.dispose()
    }

    func testProgressIsComputedCorrectly() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let expectation = XCTestExpectation(description: "Handler called")
        let receivedProgress = LockIsolated<Double?>(nil)

        let disposable = syncManager.onProgressChanged { _, progress in
            receivedProgress.value = progress
            expectation.fulfill()
        }

        // 50% progress.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 60.0,
            duration: 120.0,
            timestamp: Date()
        ))

        await fulfillment(of: [expectation], timeout: 1.0)
        XCTAssertEqual(receivedProgress.value ?? -1, 0.5, accuracy: 0.001)

        disposable.dispose()
    }

    func testProgressIsClampedTo01() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let expectation = XCTestExpectation(description: "Handler called")
        let receivedProgress = LockIsolated<Double?>(nil)

        let disposable = syncManager.onProgressChanged { _, progress in
            receivedProgress.value = progress
            expectation.fulfill()
        }

        // Over 100%.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 150.0,
            duration: 120.0,
            timestamp: Date()
        ))

        await fulfillment(of: [expectation], timeout: 1.0)
        XCTAssertEqual(receivedProgress.value ?? -1, 1.0, accuracy: 0.001)

        disposable.dispose()
    }

    func testProgressIsZeroWhenDurationIsNil() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let expectation = XCTestExpectation(description: "Handler called")
        let receivedProgress = LockIsolated<Double?>(nil)

        let disposable = syncManager.onProgressChanged { _, progress in
            receivedProgress.value = progress
            expectation.fulfill()
        }

        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 30.0,
            duration: nil,
            timestamp: Date()
        ))

        await fulfillment(of: [expectation], timeout: 1.0)
        XCTAssertEqual(receivedProgress.value ?? -1, 0.0, accuracy: 0.001)

        disposable.dispose()
    }

    // MARK: - Disposable

    func testDisposableUnregistersHandler() async throws {
        syncManager.startSyncing(videoID: "video-1")

        let callCount = LockIsolated<Int>(0)
        let disposable = syncManager.onProgressChanged { _, _ in
            callCount.value += 1
        }

        // First publish should trigger.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 10.0,
            duration: 100.0,
            timestamp: Date()
        ))
        try await Task.sleep(nanoseconds: 50_000_000) // 50ms
        XCTAssertEqual(callCount.value, 1)

        // Dispose.
        disposable.dispose()

        // Second publish should not trigger.
        await messageBus.publish(PlaybackProgressChanged(
            videoID: "video-1",
            currentTime: 20.0,
            duration: 100.0,
            timestamp: Date()
        ))
        try await Task.sleep(nanoseconds: 50_000_000) // 50ms
        XCTAssertEqual(callCount.value, 1, "Handler should not be called after disposal")
    }
}

/// A simple thread-safe wrapper for use in test closures.
final class LockIsolated<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return _value }
        set { lock.lock(); defer { lock.unlock() }; _value = newValue }
    }
    init(_ value: T) { self._value = value }
}
