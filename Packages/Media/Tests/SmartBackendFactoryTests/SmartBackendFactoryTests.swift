import XCTest
@testable import SmartBackendFactory
@testable import VideoPlayerBackend

final class SmartBackendFactoryTests: XCTestCase {
    func testDefaultEnvironmentIsDetected() {
        let factory = SmartBackendFactory()
        #if targetEnvironment(simulator)
        XCTAssertEqual(factory.environment, .simulator)
        #else
        XCTAssertEqual(factory.environment, .device)
        #endif
    }

    func testCustomEnvironmentProviderIsUsed() {
        let factory = SmartBackendFactory(environmentProvider: { .simulator })
        XCTAssertEqual(factory.environment, .simulator)

        let factory2 = SmartBackendFactory(environmentProvider: { .device })
        XCTAssertEqual(factory2.environment, .device)
    }

    func testCreateBackendReturnsAVPlayerBackend() {
        let factory = SmartBackendFactory()
        let backend = factory.createBackend()
        // Default createBackend() returns AVPlayerBackend
        XCTAssertTrue(backend is AVPlayerBackend)
    }

    func testCreateBackendReturnsNewInstanceEachTime() {
        let factory = SmartBackendFactory()
        let backend1 = factory.createBackend()
        let backend2 = factory.createBackend()
        XCTAssertFalse(backend1 === backend2)
    }

    // MARK: - Phase 3: Format-Aware Routing Tests

    func testCreateBackendForURLWithAutoSelection() {
        let factory = SmartBackendFactory(
            environmentProvider: { .device },
            selection: .auto
        )

        // Standard format (MP4) should use AVPlayer on device
        let mp4URL = URL(string: "https://example.com/video.mp4")!
        let backend1 = factory.createBackend(for: mp4URL)
        #if targetEnvironment(simulator)
        XCTAssertTrue(backend1 is AVPlayerBackend)
        #else
        XCTAssertTrue(backend1 is AVPlayerBackend)
        #endif

        // HLS should use AVPlayer
        let hlsURL = URL(string: "https://example.com/stream.m3u8")!
        let backend2 = factory.createBackend(for: hlsURL)
        XCTAssertTrue(backend2 is AVPlayerBackend)
    }

    func testCreateBackendForSpecialFormatsOnDevice() {
        let factory = SmartBackendFactory(
            environmentProvider: { .device },
            selection: .auto
        )

        // RTMP should use ijkplayer on device
        let rtmpURL = URL(string: "rtmp://example.com/live/stream")!
        let backend1 = factory.createBackend(for: rtmpURL)
        #if targetEnvironment(simulator)
        // Simulator falls back to AVPlayer
        XCTAssertTrue(backend1 is AVPlayerBackend)
        #else
        XCTAssertTrue(backend1 is IJKPlayerBackend)
        #endif

        // FLV should use ijkplayer on device
        let flvURL = URL(string: "https://example.com/video.flv")!
        let backend2 = factory.createBackend(for: flvURL)
        #if targetEnvironment(simulator)
        XCTAssertTrue(backend2 is AVPlayerBackend)
        #else
        XCTAssertTrue(backend2 is IJKPlayerBackend)
        #endif

        // MKV should use ijkplayer on device
        let mkvURL = URL(string: "https://example.com/video.mkv")!
        let backend3 = factory.createBackend(for: mkvURL)
        #if targetEnvironment(simulator)
        XCTAssertTrue(backend3 is AVPlayerBackend)
        #else
        XCTAssertTrue(backend3 is IJKPlayerBackend)
        #endif
    }

    func testCreateBackendForSpecialFormatsOnSimulator() {
        let factory = SmartBackendFactory(
            environmentProvider: { .simulator },
            selection: .auto
        )

        // Even special formats should use AVPlayer on simulator
        let rtmpURL = URL(string: "rtmp://example.com/live/stream")!
        let backend = factory.createBackend(for: rtmpURL)
        XCTAssertTrue(backend is AVPlayerBackend)
    }

    func testExplicitAVPlayerSelection() {
        let factory = SmartBackendFactory(
            environmentProvider: { .device },
            selection: .avplayer
        )

        // Even MKV should use AVPlayer when explicitly selected
        let mkvURL = URL(string: "https://example.com/video.mkv")!
        let backend = factory.createBackend(for: mkvURL)
        XCTAssertTrue(backend is AVPlayerBackend)
    }

    func testExplicitIJKPlayerSelection() {
        let factory = SmartBackendFactory(
            environmentProvider: { .device },
            selection: .ijkplayer
        )

        // Standard format should use ijkplayer when explicitly selected
        let mp4URL = URL(string: "https://example.com/video.mp4")!
        let backend = factory.createBackend(for: mp4URL)
        #if targetEnvironment(simulator)
        // Simulator falls back to AVPlayer
        XCTAssertTrue(backend is AVPlayerBackend)
        #else
        XCTAssertTrue(backend is IJKPlayerBackend)
        #endif
    }

    func testExplicitIJKPlayerOnSimulatorFallsBack() {
        let factory = SmartBackendFactory(
            environmentProvider: { .simulator },
            selection: .ijkplayer
        )

        // ijkplayer selection on simulator should fall back to AVPlayer
        let mp4URL = URL(string: "https://example.com/video.mp4")!
        let backend = factory.createBackend(for: mp4URL)
        XCTAssertTrue(backend is AVPlayerBackend)
    }

    // MARK: - BackendSelection Enum Tests

    func testBackendSelectionEquatable() {
        XCTAssertEqual(BackendSelection.auto, .auto)
        XCTAssertEqual(BackendSelection.avplayer, .avplayer)
        XCTAssertEqual(BackendSelection.ijkplayer, .ijkplayer)
        XCTAssertNotEqual(BackendSelection.auto, .avplayer)
    }

    // MARK: - PlayerEnvironment Enum Tests

    func testPlayerEnvironmentEquatable() {
        XCTAssertEqual(PlayerEnvironment.simulator, .simulator)
        XCTAssertEqual(PlayerEnvironment.device, .device)
        XCTAssertNotEqual(PlayerEnvironment.simulator, .device)
    }
}
