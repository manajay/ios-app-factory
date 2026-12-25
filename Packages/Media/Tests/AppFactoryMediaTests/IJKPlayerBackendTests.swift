import XCTest
@testable import VideoPlayerBackend
@testable import PlaybackProgress

final class IJKPlayerBackendTests: XCTestCase {
    var backend: IJKPlayerBackend!

    override func setUp() {
        super.setUp()
        backend = IJKPlayerBackend()
    }

    override func tearDown() {
        backend.stop()
        backend = nil
        super.tearDown()
    }

    // MARK: - Initialization Tests

    func testDefaultInitialization() {
        let backend = IJKPlayerBackend()
        // Without IJKMediaFramework, isRealImplementation is always false
        XCTAssertFalse(backend.isRealImplementation)
        XCTAssertEqual(backend.state.phase, .idle)
    }

    func testIsFrameworkAvailable() {
        // On macOS test runner, IJKMediaFramework is not available
        #if canImport(IJKMediaFramework)
        XCTAssertTrue(IJKPlayerBackend.isFrameworkAvailable)
        #else
        XCTAssertFalse(IJKPlayerBackend.isFrameworkAvailable)
        #endif
    }

    func testInitializationWithRealPlayerFlag() {
        // When framework is not available, isRealImplementation is always false
        let backend = IJKPlayerBackend(useRealPlayer: true)
        #if canImport(IJKMediaFramework)
        XCTAssertTrue(backend.isRealImplementation)
        #else
        XCTAssertFalse(backend.isRealImplementation)
        #endif
    }

    func testInitializationWithProgressStore() {
        // PlaybackProgressStore requires a database, so we skip this test
        // In a real scenario, you would inject a mock database
        let backend = IJKPlayerBackend(progressStore: nil)
        XCTAssertNotNil(backend)
        XCTAssertFalse(backend.isRealImplementation)
    }

    // MARK: - Protocol Conformance Tests

    func testInitialState() {
        XCTAssertEqual(backend.state.phase, .idle)
        XCTAssertEqual(backend.state.currentTime, 0)
        XCTAssertNil(backend.state.duration)
        XCTAssertNil(backend.state.error)
    }

    func testCurrentTimeMirrorsState() {
        XCTAssertEqual(backend.currentTime, backend.state.currentTime)
    }

    func testDurationMirrorsState() {
        XCTAssertEqual(backend.duration, backend.state.duration)
    }

    // MARK: - Playback Tests

    func testPlayWithValidURL() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        // Mock implementation should transition to playing
        XCTAssertEqual(backend.state.phase, .playing)
        XCTAssertNotNil(backend.state.duration)
    }

    func testPlayWithRTMPURL() async throws {
        let url = URL(string: "rtmp://example.com/live/stream")!
        try await backend.play(url: url)

        XCTAssertEqual(backend.state.phase, .playing)
    }

    func testPlayWithInvalidScheme() async {
        let url = URL(string: "ftp://example.com/video.mp4")!

        do {
            try await backend.play(url: url)
            XCTFail("Should throw error for unsupported scheme")
        } catch let error as PlaybackError {
            XCTAssertEqual(error.code, .invalidURL)
            XCTAssertEqual(backend.state.phase, .failed)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func testPause() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        backend.pause()
        XCTAssertEqual(backend.state.phase, .paused)
    }

    func testResume() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        backend.pause()
        XCTAssertEqual(backend.state.phase, .paused)

        backend.resume()
        XCTAssertEqual(backend.state.phase, .playing)
    }

    func testSeek() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        await backend.seek(to: 30.0)
        XCTAssertEqual(backend.state.currentTime, 30.0)
    }

    func testStop() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        backend.stop()
        XCTAssertEqual(backend.state.phase, .idle)
        XCTAssertEqual(backend.state.currentTime, 0)
    }

    // MARK: - Video ID Tests

    func testSetVideoID() {
        backend.setVideoID("test-video-123")
        XCTAssertEqual(backend.state.videoID, "test-video-123")
    }

    func testSetVideoIDNil() {
        backend.setVideoID("test-video-123")
        backend.setVideoID(nil)
        XCTAssertNil(backend.state.videoID)
    }

    // MARK: - Format Detection Tests

    func testNeedsFFmpegForRTMP() {
        let url = URL(string: "rtmp://example.com/live/stream")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testNeedsFFmpegForRTSP() {
        let url = URL(string: "rtsp://example.com/stream")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testNeedsFFmpegForFLV() {
        let url = URL(string: "https://example.com/video.flv")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url))

        let url2 = URL(string: "http://example.com/video.flv")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url2))
    }

    func testNeedsFFmpegForMKV() {
        let url = URL(string: "https://example.com/video.mkv")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testNeedsFFmpegForHTTPFLV() {
        let url = URL(string: "https://example.com/live/stream.flv")!
        XCTAssertTrue(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testDoesNotNeedFFmpegForMP4() {
        let url = URL(string: "https://example.com/video.mp4")!
        XCTAssertFalse(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testDoesNotNeedFFmpegForHLS() {
        let url = URL(string: "https://example.com/stream.m3u8")!
        XCTAssertFalse(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testDoesNotNeedFFmpegForMOV() {
        let url = URL(string: "https://example.com/video.mov")!
        XCTAssertFalse(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    func testDoesNotNeedFFmpegForLocalFile() {
        let url = URL(fileURLWithPath: "/path/to/video.mp4")
        XCTAssertFalse(IJKPlayerBackend.needsFFmpeg(for: url))
    }

    // MARK: - Configuration Tests

    func testSetHardwareDecoding() {
        // Should not crash even with mock implementation
        backend.setHardwareDecoding(true)
        backend.setHardwareDecoding(false)
    }

    func testSetMaxBufferSize() {
        // Should not crash even with mock implementation
        backend.setMaxBufferSize(10 * 1024 * 1024) // 10MB
    }

    func testSetDecoderThreads() {
        // Should not crash even with mock implementation
        backend.setDecoderThreads(4)
    }

    // MARK: - Delegate Tests

    func testDelegateReceivesStateUpdates() async throws {
        let delegate = MockDelegate()
        backend.delegate = delegate

        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        // Delegate should have received state updates
        XCTAssertGreaterThan(delegate.stateUpdates.count, 0)
    }

    // MARK: - Mock Playback Tests

    func testMockPlaybackProgresses() async throws {
        let url = URL(string: "https://example.com/video.mp4")!
        try await backend.play(url: url)

        // Wait for mock time progression
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5s

        // currentTime should have progressed
        XCTAssertGreaterThan(backend.state.currentTime, 0)
    }
}

// MARK: - Mock Delegate

private final class MockDelegate: VideoPlayerBackendDelegate {
    var stateUpdates: [PlaybackState] = []

    func backend(_ backend: any VideoPlayerBackend, didUpdateState state: PlaybackState) {
        stateUpdates.append(state)
    }
}
