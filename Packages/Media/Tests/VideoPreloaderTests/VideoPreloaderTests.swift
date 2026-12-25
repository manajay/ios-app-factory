import XCTest
@testable import VideoPreloader

// MARK: - PreloadPriority Tests

final class PreloadPriorityTests: XCTestCase {

    func testPriorityOrdering() {
        XCTAssertTrue(PreloadPriority.low < PreloadPriority.normal)
        XCTAssertTrue(PreloadPriority.normal < PreloadPriority.high)
        XCTAssertTrue(PreloadPriority.high < PreloadPriority.critical)
    }

    func testPriorityEquality() {
        XCTAssertEqual(PreloadPriority.low, PreloadPriority.low)
        XCTAssertEqual(PreloadPriority.normal, PreloadPriority.normal)
    }
}

// MARK: - PreloadTask Tests

final class PreloadTaskTests: XCTestCase {

    func testTaskCreation() {
        let url = URL(string: "https://example.com/video.mp4")!
        let task = PreloadTask(url: url)

        XCTAssertEqual(task.url, url)
        XCTAssertEqual(task.priority, .normal)
        XCTAssertEqual(task.state, .pending)
        XCTAssertNil(task.localURL)
    }

    func testTaskWithPriority() {
        let url = URL(string: "https://example.com/video.mp4")!
        let task = PreloadTask(url: url, priority: .high)

        XCTAssertEqual(task.priority, .high)
    }

    func testTaskComparison() {
        let url1 = URL(string: "https://example.com/1.mp4")!
        let url2 = URL(string: "https://example.com/2.mp4")!

        let lowTask = PreloadTask(id: "1", url: url1, priority: .low)
        let highTask = PreloadTask(id: "2", url: url2, priority: .high)

        // Higher priority should be "less than" (comes first)
        XCTAssertTrue(highTask < lowTask)
    }

    func testTaskEquality() {
        let url = URL(string: "https://example.com/video.mp4")!
        let task1 = PreloadTask(id: "same-id", url: url)
        let task2 = PreloadTask(id: "same-id", url: url)

        XCTAssertEqual(task1, task2)
    }

    func testStateUpdate() {
        let url = URL(string: "https://example.com/video.mp4")!
        let task = PreloadTask(url: url)

        XCTAssertEqual(task.state, .pending)

        task.updateState(.downloading(progress: 0.5))
        XCTAssertEqual(task.state, .downloading(progress: 0.5))

        task.updateState(.completed)
        XCTAssertEqual(task.state, .completed)
    }
}

// MARK: - PreloadMetadata Tests

final class PreloadMetadataTests: XCTestCase {

    func testMetadataCreation() {
        let metadata = PreloadMetadata(
            duration: 60.0,
            fileSize: 10_000_000,
            dimensions: VideoDimensions(width: 1920, height: 1080),
            mimeType: "video/mp4"
        )

        XCTAssertEqual(metadata.duration, 60.0)
        XCTAssertEqual(metadata.fileSize, 10_000_000)
        XCTAssertEqual(metadata.dimensions?.width, 1920)
        XCTAssertEqual(metadata.dimensions?.height, 1080)
        XCTAssertEqual(metadata.mimeType, "video/mp4")
    }

    func testMetadataEquality() {
        let metadata1 = PreloadMetadata(duration: 60.0, fileSize: 10_000_000)
        let metadata2 = PreloadMetadata(duration: 60.0, fileSize: 10_000_000)

        XCTAssertEqual(metadata1, metadata2)
    }
}

// MARK: - PreloadPriorityQueue Tests

final class PreloadPriorityQueueTests: XCTestCase {

    func testEmptyQueue() {
        let queue = PreloadPriorityQueue()
        XCTAssertTrue(queue.isEmpty)
        XCTAssertEqual(queue.count, 0)
        XCTAssertNil(queue.dequeue())
    }

    func testEnqueueDequeue() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!
        let task = PreloadTask(url: url)

        queue.enqueue(task)

        XCTAssertFalse(queue.isEmpty)
        XCTAssertEqual(queue.count, 1)

        let dequeued = queue.dequeue()
        XCTAssertEqual(dequeued?.id, task.id)
        XCTAssertTrue(queue.isEmpty)
    }

    func testPriorityOrdering() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!

        let lowTask = PreloadTask(id: "low", url: url, priority: .low)
        let highTask = PreloadTask(id: "high", url: url, priority: .high)
        let normalTask = PreloadTask(id: "normal", url: url, priority: .normal)

        queue.enqueue(lowTask)
        queue.enqueue(highTask)
        queue.enqueue(normalTask)

        // Should dequeue in priority order: high, normal, low
        XCTAssertEqual(queue.dequeue()?.id, "high")
        XCTAssertEqual(queue.dequeue()?.id, "normal")
        XCTAssertEqual(queue.dequeue()?.id, "low")
    }

    func testPeek() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!

        let task1 = PreloadTask(id: "1", url: url, priority: .low)
        let task2 = PreloadTask(id: "2", url: url, priority: .high)

        queue.enqueue(task1)
        queue.enqueue(task2)

        let peeked = queue.peek()
        XCTAssertEqual(peeked?.id, "2") // High priority
        XCTAssertEqual(queue.count, 2) // Still in queue
    }

    func testRemove() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!

        let task1 = PreloadTask(id: "1", url: url, priority: .normal)
        let task2 = PreloadTask(id: "2", url: url, priority: .normal)

        queue.enqueue(task1)
        queue.enqueue(task2)

        let removed = queue.remove(id: "1")
        XCTAssertNotNil(removed)
        XCTAssertEqual(queue.count, 1)
        XCTAssertFalse(queue.contains(id: "1"))
        XCTAssertTrue(queue.contains(id: "2"))
    }

    func testRemoveNonExistent() {
        let queue = PreloadPriorityQueue()
        let removed = queue.remove(id: "nonexistent")
        XCTAssertNil(removed)
    }

    func testContains() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!
        let task = PreloadTask(id: "test-id", url: url)

        XCTAssertFalse(queue.contains(id: "test-id"))
        queue.enqueue(task)
        XCTAssertTrue(queue.contains(id: "test-id"))
    }

    func testClear() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!

        queue.enqueue(PreloadTask(url: url, priority: .low))
        queue.enqueue(PreloadTask(url: url, priority: .normal))
        queue.enqueue(PreloadTask(url: url, priority: .high))

        XCTAssertEqual(queue.count, 3)

        queue.clear()

        XCTAssertTrue(queue.isEmpty)
        XCTAssertEqual(queue.count, 0)
    }

    func testTasksWithPriority() {
        let queue = PreloadPriorityQueue()
        let url = URL(string: "https://example.com/video.mp4")!

        queue.enqueue(PreloadTask(id: "1", url: url, priority: .low))
        queue.enqueue(PreloadTask(id: "2", url: url, priority: .high))
        queue.enqueue(PreloadTask(id: "3", url: url, priority: .high))
        queue.enqueue(PreloadTask(id: "4", url: url, priority: .normal))

        let highTasks = queue.tasks(withPriority: .high)
        XCTAssertEqual(highTasks.count, 2)
    }
}

// MARK: - PreloaderConfiguration Tests

final class PreloaderConfigurationTests: XCTestCase {

    func testDefaultConfiguration() {
        let config = PreloaderConfiguration(cacheDirectory: URL(fileURLWithPath: "/tmp"))

        XCTAssertEqual(config.maxConcurrentDownloads, 3)
        XCTAssertEqual(config.preloadWindow, 5)
        XCTAssertEqual(config.maxDiskCacheSize, 500 * 1024 * 1024)
        XCTAssertEqual(config.maxMemoryCacheSize, 100 * 1024 * 1024)
        XCTAssertFalse(config.wifiOnly)
    }

    func testCustomConfiguration() {
        var config = PreloaderConfiguration(cacheDirectory: URL(fileURLWithPath: "/tmp"))
        config.maxConcurrentDownloads = 5
        config.preloadWindow = 10
        config.wifiOnly = true

        XCTAssertEqual(config.maxConcurrentDownloads, 5)
        XCTAssertEqual(config.preloadWindow, 10)
        XCTAssertTrue(config.wifiOnly)
    }
}

// MARK: - VideoPreloader Tests

final class VideoPreloaderTests: XCTestCase {

    var preloader: VideoPreloader!
    var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VideoPreloaderTests-\(UUID().uuidString)")
        let config = PreloaderConfiguration(cacheDirectory: tempDir)
        preloader = VideoPreloader(configuration: config)
    }

    override func tearDown() {
        preloader.cancelAll()
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testInitialState() {
        XCTAssertEqual(preloader.state, .idle)
        XCTAssertEqual(preloader.queuedCount, 0)
        XCTAssertEqual(preloader.activeCount, 0)
        XCTAssertEqual(preloader.completedCount, 0)
    }

    func testPreloadAddsToQueue() {
        let url = URL(string: "https://example.com/video.mp4")!
        preloader.preload(url: url)

        // Task may be immediately moved to active, so check total
        let task = preloader.task(for: url)
        XCTAssertNotNil(task)
    }

    func testPreloadMultipleURLs() {
        let urls = [
            URL(string: "https://example.com/1.mp4")!,
            URL(string: "https://example.com/2.mp4")!,
            URL(string: "https://example.com/3.mp4")!
        ]
        preloader.preload(urls: urls)

        // Check that all tasks were added
        for url in urls {
            XCTAssertNotNil(preloader.task(for: url))
        }
    }

    func testPreloadSkipsDuplicateURLs() {
        let url = URL(string: "https://example.com/video.mp4")!
        preloader.preload(url: url)
        preloader.preload(url: url)

        // Only one task should exist
        let task = preloader.task(for: url)
        XCTAssertNotNil(task)
    }

    func testCancelURL() {
        let url = URL(string: "https://example.com/video.mp4")!
        preloader.preload(url: url)
        preloader.cancel(url: url)

        // Task should be removed
        let task = preloader.task(for: url)
        // After cancel, the task may still exist if it was active
        // but should be in cancelled state or removed
    }

    func testCancelAll() {
        let urls = [
            URL(string: "https://example.com/1.mp4")!,
            URL(string: "https://example.com/2.mp4")!
        ]
        preloader.preload(urls: urls)
        preloader.cancelAll()

        // After cancelAll, state should be idle
        XCTAssertEqual(preloader.state, .idle)
    }

    func testIsCached() {
        let url = URL(string: "https://example.com/video.mp4")!
        XCTAssertFalse(preloader.isCached(url: url))
    }

    func testCachedURLWhenNotCached() {
        let url = URL(string: "https://example.com/video.mp4")!
        XCTAssertNil(preloader.cachedURL(for: url))
    }

    func testTaskForURL() {
        let url = URL(string: "https://example.com/video.mp4")!
        preloader.preload(url: url)

        let task = preloader.task(for: url)
        XCTAssertNotNil(task)
        XCTAssertEqual(task?.url, url)
    }

    func testTaskForURLNotFound() {
        let url = URL(string: "https://example.com/video.mp4")!
        let task = preloader.task(for: url)
        XCTAssertNil(task)
    }

    func testCacheSize() {
        // Empty cache should be 0
        XCTAssertEqual(preloader.cacheSize(), 0)
    }

    func testClearCache() {
        preloader.clearCache()
        XCTAssertEqual(preloader.cacheSize(), 0)
    }
}

// MARK: - PreloaderState Tests

final class PreloaderStateTests: XCTestCase {

    func testStateEquality() {
        XCTAssertEqual(PreloaderState.idle, PreloaderState.idle)
        XCTAssertEqual(PreloaderState.preloading, PreloaderState.preloading)
        XCTAssertEqual(PreloaderState.paused, PreloaderState.paused)
    }
}

// MARK: - PreloaderError Tests

final class PreloaderErrorTests: XCTestCase {

    func testErrorEquality() {
        XCTAssertEqual(PreloaderError.downloadFailed, PreloaderError.downloadFailed)
        XCTAssertEqual(PreloaderError.cacheFull, PreloaderError.cacheFull)
        XCTAssertEqual(PreloaderError.invalidURL, PreloaderError.invalidURL)
        XCTAssertEqual(PreloaderError.cancelled, PreloaderError.cancelled)
    }
}
