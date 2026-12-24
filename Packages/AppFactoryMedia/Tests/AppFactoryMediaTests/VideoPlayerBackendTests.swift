import XCTest
@testable import VideoPlayerBackend
@testable import PlaybackProgress

final class VideoPlayerBackendTests: XCTestCase {
    // MARK: - PlaybackState

    func testPlaybackStateDefaults() {
        let state = PlaybackState()
        XCTAssertEqual(state.phase, .idle)
        XCTAssertEqual(state.currentTime, 0)
        XCTAssertNil(state.duration)
        XCTAssertNil(state.error)
        XCTAssertNil(state.videoID)
    }

    func testPlaybackStateProgress() {
        var state = PlaybackState(phase: .playing, currentTime: 30, duration: 120)
        XCTAssertEqual(state.progress, 0.25)

        state.currentTime = 120
        XCTAssertEqual(state.progress, 1.0)

        state.currentTime = 0
        XCTAssertEqual(state.progress, 0.0)

        // Unknown duration → nil progress.
        let noDuration = PlaybackState(phase: .playing, currentTime: 30, duration: nil)
        XCTAssertNil(noDuration.progress)

        // Zero duration → nil progress (avoid division by zero).
        let zeroDuration = PlaybackState(phase: .playing, currentTime: 30, duration: 0)
        XCTAssertNil(zeroDuration.progress)
    }

    func testPlaybackStateProgressClamped() {
        let state = PlaybackState(phase: .playing, currentTime: 200, duration: 100)
        XCTAssertEqual(state.progress, 1.0)
    }

    func testPlaybackStateCodable() throws {
        let original = PlaybackState(
            phase: .paused,
            currentTime: 42.5,
            duration: 120.0,
            error: PlaybackError(code: .networkFailure, message: "timeout"),
            videoID: "video-1"
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PlaybackState.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    // MARK: - AVPlayerBackend

    func testAVPlayerBackendInitialState() {
        let backend = AVPlayerBackend()
        XCTAssertEqual(backend.state.phase, .idle)
        XCTAssertEqual(backend.currentTime, 0)
        XCTAssertNil(backend.duration)
    }

    func testAVPlayerBackendPlayWithInvalidSchemeThrows() async {
        let backend = AVPlayerBackend()
        do {
            try await backend.play(url: URL(string: "ftp://example.com/video.mp4")!)
            XCTFail("Expected error for unsupported scheme")
        } catch let error as PlaybackError {
            XCTAssertEqual(error.code, .invalidURL)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func testAVPlayerBackendStopResetsState() async {
        let backend = AVPlayerBackend()
        backend.stop()
        XCTAssertEqual(backend.state.phase, .idle)
        XCTAssertEqual(backend.currentTime, 0)
    }

    func testAVPlayerBackendPauseResumeAreNoOpsWhenIdle() {
        let backend = AVPlayerBackend()
        // Should not crash or change state.
        backend.pause()
        backend.resume()
        XCTAssertEqual(backend.state.phase, .idle)
    }
}
