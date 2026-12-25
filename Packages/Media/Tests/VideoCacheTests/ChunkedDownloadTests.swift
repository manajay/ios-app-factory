import XCTest
@testable import VideoCache

final class ChunkedDownloadTests: XCTestCase {

    // MARK: - MediaTaskPriority

    func testPriorityOrdering() {
        XCTAssertTrue(MediaTaskPriority.low < MediaTaskPriority.normal)
        XCTAssertTrue(MediaTaskPriority.normal < MediaTaskPriority.high)
        XCTAssertFalse(MediaTaskPriority.high < MediaTaskPriority.low)
    }

    func testPriorityRawValues() {
        XCTAssertEqual(MediaTaskPriority.low.rawValue, 0)
        XCTAssertEqual(MediaTaskPriority.normal.rawValue, 1)
        XCTAssertEqual(MediaTaskPriority.high.rawValue, 2)
    }

    // MARK: - DownloadTask

    func testDownloadTaskCreation() {
        let url = URL(string: "https://example.com/video.mp4")!
        let resource = MediaResourceID(sourceURL: url)
        let task = DownloadTask(resource: resource, priority: .high, totalBytes: 1000)

        XCTAssertEqual(task.resource.sourceURL, url)
        XCTAssertEqual(task.priority, .high)
        XCTAssertEqual(task.totalBytes, 1000)
        XCTAssertEqual(task.progress, 0)
        XCTAssertFalse(task.isComplete)
        XCTAssertTrue(task.completedRanges.isEmpty)
    }

    func testDownloadTaskProgress() {
        var task = DownloadTask(
            resource: MediaResourceID(sourceURL: URL(string: "https://example.com/f")!),
            totalBytes: 100
        )

        XCTAssertEqual(task.progress, 0)

        task.completedRanges = [0...49]
        XCTAssertEqual(task.progress, 0.5)
        XCTAssertEqual(task.downloadedBytes, 50)

        task.completedRanges = [0...99]
        XCTAssertEqual(task.progress, 1.0)
        XCTAssertTrue(task.isComplete)
    }

    func testDownloadTaskMultipleRanges() {
        var task = DownloadTask(
            resource: MediaResourceID(sourceURL: URL(string: "https://example.com/f")!),
            totalBytes: 100
        )

        task.completedRanges = [0...24, 50...74]
        XCTAssertEqual(task.downloadedBytes, 50)
        XCTAssertEqual(task.progress, 0.5)
    }

    func testDownloadTaskZeroBytes() {
        let task = DownloadTask(
            resource: MediaResourceID(sourceURL: URL(string: "https://example.com/f")!),
            totalBytes: 0
        )
        XCTAssertEqual(task.progress, 0)
        XCTAssertFalse(task.isComplete)
    }

    // MARK: - MediaResourceID

    func testResourceIDEquality() {
        let url = URL(string: "https://example.com/video.mp4")!
        let a = MediaResourceID(sourceURL: url)
        let b = MediaResourceID(sourceURL: url)
        let c = MediaResourceID(sourceURL: url, contentHash: "abc123")

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c) // different contentHash
    }

    func testResourceIDCodable() throws {
        let url = URL(string: "https://example.com/video.mp4")!
        let original = MediaResourceID(sourceURL: url, contentHash: "abc123")

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MediaResourceID.self, from: data)

        XCTAssertEqual(decoded.sourceURL, original.sourceURL)
        XCTAssertEqual(decoded.contentHash, original.contentHash)
    }

    // MARK: - ChunkedDownloader Part Planning

    func testPartPlanning() {
        let downloader = ChunkedDownloader(
            sourceURL: URL(string: "https://example.com/f")!,
            destinationURL: URL(fileURLWithPath: "/tmp/test"),
            partSize: 2048,  // must be >= 1024 (minimum enforced)
            maxConcurrent: 2
        )

        XCTAssertEqual(downloader.partSize, 2048)
        XCTAssertEqual(downloader.maxConcurrent, 2)
    }

    func testChunkedDownloaderInitialState() {
        let downloader = ChunkedDownloader(
            sourceURL: URL(string: "https://example.com/f")!,
            destinationURL: URL(fileURLWithPath: "/tmp/test")
        )

        XCTAssertEqual(downloader.totalBytes, 0)
        XCTAssertTrue(downloader.completedRanges.isEmpty)
        XCTAssertEqual(downloader.currentProgress, 0)
    }

    // MARK: - ContentAddressedStore

    func testStoreAndRetrieve() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        // Create a test file.
        let testFile = tempDir.appendingPathComponent("test-input.txt")
        try "Hello, World!".data(using: .utf8)!.write(to: testFile)

        // Store it.
        let hash = try store.store(from: testFile)
        XCTAssertFalse(hash.isEmpty)
        XCTAssertEqual(hash.count, 32) // MD5 = 32 hex chars

        // Retrieve it.
        let retrieved = store.retrieve(hash: hash)
        XCTAssertNotNil(retrieved)
        XCTAssertTrue(FileManager.default.fileExists(atPath: retrieved!.path))

        // Verify content.
        let content = try String(contentsOf: retrieved!, encoding: .utf8)
        XCTAssertEqual(content, "Hello, World!")
    }

    func testStoreDeduplication() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-dedup-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        // Create two files with identical content.
        let file1 = tempDir.appendingPathComponent("file1.txt")
        let file2 = tempDir.appendingPathComponent("file2.txt")
        try "Same content".data(using: .utf8)!.write(to: file1)
        try "Same content".data(using: .utf8)!.write(to: file2)

        // Store both.
        let hash1 = try store.store(from: file1)
        let hash2 = try store.store(from: file2)

        // Same hash — deduplicated!
        XCTAssertEqual(hash1, hash2)
        XCTAssertEqual(store.entryCount, 1) // Only one file stored
        XCTAssertEqual(store.referenceCount(hash: hash1), 2) // Two references
    }

    func testReferenceCounting() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-ref-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        let testFile = tempDir.appendingPathComponent("test.txt")
        try "Content".data(using: .utf8)!.write(to: testFile)

        let hash = try store.store(from: testFile)
        XCTAssertEqual(store.referenceCount(hash: hash), 1)

        store.addReference(hash: hash)
        XCTAssertEqual(store.referenceCount(hash: hash), 2)

        // File should still exist.
        XCTAssertNotNil(store.retrieve(hash: hash))

        store.removeReference(hash: hash)
        XCTAssertEqual(store.referenceCount(hash: hash), 1)

        // Still exists with ref count 1.
        XCTAssertNotNil(store.retrieve(hash: hash))

        store.removeReference(hash: hash)
        XCTAssertEqual(store.referenceCount(hash: hash), 0)

        // File should be deleted now.
        XCTAssertNil(store.retrieve(hash: hash))
    }

    func testCopyVsStore() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-copy-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        let testFile = tempDir.appendingPathComponent("source.txt")
        try "Content".data(using: .utf8)!.write(to: testFile)

        // copy() keeps the source file.
        let hash = try store.copy(from: testFile)
        XCTAssertTrue(FileManager.default.fileExists(atPath: testFile.path)) // source still exists
        XCTAssertNotNil(store.retrieve(hash: hash))
    }

    func testContains() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-contains-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        XCTAssertFalse(store.contains(hash: "nonexistent"))

        let testFile = tempDir.appendingPathComponent("test.txt")
        try "Data".data(using: .utf8)!.write(to: testFile)
        let hash = try store.store(from: testFile)

        XCTAssertTrue(store.contains(hash: hash))
    }

    func testTotalSize() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-size-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)
        XCTAssertEqual(store.totalSize, 0)

        let testFile = tempDir.appendingPathComponent("test.txt")
        let content = "Hello, World!" // 13 bytes
        try content.data(using: .utf8)!.write(to: testFile)
        _ = try store.store(from: testFile)

        XCTAssertEqual(store.totalSize, Int64(content.utf8.count))
    }

    func testRemoveAll() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cas-rm-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ContentAddressedStore(rootDirectory: tempDir)

        let testFile = tempDir.appendingPathComponent("test.txt")
        try "Data".data(using: .utf8)!.write(to: testFile)
        _ = try store.store(from: testFile)

        XCTAssertEqual(store.entryCount, 1)

        try store.removeAll()
        XCTAssertEqual(store.entryCount, 0)
        XCTAssertEqual(store.totalSize, 0)
    }

    // MARK: - ChunkedDownloadError

    func testChunkedDownloadErrorEquatable() {
        XCTAssertEqual(ChunkedDownloadError.sizeUnknown, ChunkedDownloadError.sizeUnknown)
        XCTAssertEqual(ChunkedDownloadError.cancelled, ChunkedDownloadError.cancelled)
        XCTAssertEqual(ChunkedDownloadError.httpError(404), ChunkedDownloadError.httpError(404))
        XCTAssertNotEqual(ChunkedDownloadError.httpError(404), ChunkedDownloadError.httpError(500))
    }
}
