import Foundation
import PlaybackProgress

/// ijkplayer-based `VideoPlayerBackend` implementation.
///
/// `IJKPlayerBackend` wraps the Bilibili ijkplayer library to provide
/// extended format support beyond what AVPlayer offers natively.
///
/// ## Supported Formats
///
/// ijkplayer (via FFmpeg) supports:
/// - Container formats: MKV, FLV, AVI, RMVB, TS, etc.
/// - Streaming protocols: RTMP, HLS, HTTP-FLV, RTSP
/// - Codecs: H.264, H.265/HEVC, VP9, AV1 (depending on build)
///
/// ## Integration Requirements
///
/// To use the real ijkplayer backend, you need to:
///
/// 1. Add the ijkplayer XCFramework to your project:
///    ```
///    // Package.swift or Xcode project
///    .binaryTarget(
///        name: "IJKMediaFramework",
///        url: "https://github.com/leo8103lee/ijkplayer/releases/download/v0.1.0/IJKMediaFramework.xcframework.zip",
///        checksum: "..."
///    )
///    ```
///
/// 2. Import the framework:
///    ```swift
///    import IJKMediaFramework
///    ```
///
/// 3. Replace the mock implementation with actual IJKMediaFramework calls.
///
/// ## Simulator Compatibility
///
/// The ijkplayer XCFramework from leo8103lee/ijkplayer includes:
/// - `ios-arm64` slice for physical devices
/// - `ios-arm64_x86_64-simulator` slice for simulators
///
/// However, for development convenience, `SmartBackendFactory` automatically
/// uses `AVPlayerBackend` on the simulator. This mock implementation serves
/// as a placeholder and testing aid.
///
/// ## Thread Safety
///
/// All mutable state is accessed on `serializationQueue`. The public
/// `state` snapshot is read atomically via a lock-protected copy.
public final class IJKPlayerBackend: VideoPlayerBackend {
    // MARK: - Properties

    private let serializationQueue = DispatchQueue(label: "AppFactoryMedia.IJKPlayerBackend.serial")

    /// Lock protecting the cached state snapshot.
    private let stateLock = NSLock()
    private var _state: PlaybackState = PlaybackState()

    /// Progress persistence.
    private let progressStore: PlaybackProgressStore?

    /// Timer for periodic progress saves.
    private var progressSaveTimer: DispatchSourceTimer?
    private let progressSaveInterval: TimeInterval = 5.0

    public weak var delegate: (any VideoPlayerBackendDelegate)?

    // MARK: - ijkplayer Properties (Mock)

    /// Whether this is using the real ijkplayer or mock implementation.
    /// In production with IJKMediaFramework integrated, this would be `true`.
    public let isRealImplementation: Bool

    /// The underlying ijkplayer instance (mock: nil).
    /// When integrated, this would be `IJKMediaPlayback` protocol instance.
    private var player: AnyObject?

    // MARK: - Init / Deinit

    /// Creates an ijkplayer backend.
    ///
    /// - Parameters:
    ///   - progressStore: Optional store for persisting playback progress.
    ///   - useRealPlayer: Whether to attempt using the real ijkplayer.
    ///     Defaults to `false` (mock implementation) since the XCFramework
    ///     may not be integrated.
    public init(
        progressStore: PlaybackProgressStore? = nil,
        useRealPlayer: Bool = false
    ) {
        self.progressStore = progressStore

        #if canImport(IJKMediaFramework)
        if useRealPlayer {
            self.isRealImplementation = true
            // Initialize real ijkplayer
            // self.player = IJKFFMoviePlayerController(...)
        } else {
            self.isRealImplementation = false
        }
        #else
        self.isRealImplementation = false
        _ = useRealPlayer // Suppress unused parameter warning
        #endif
    }

    deinit {
        progressSaveTimer?.cancel()
        player = nil
    }

    // MARK: - VideoPlayerBackend

    public var state: PlaybackState {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _state
    }

    public func play(url: URL) async throws {
        // Validate URL scheme
        let supportedSchemes = ["http", "https", "file", "rtmp", "rtsp", "hls"]
        guard let scheme = url.scheme?.lowercased(), supportedSchemes.contains(scheme) else {
            let error = PlaybackError(
                code: .invalidURL,
                message: "Unsupported URL scheme: \(url.scheme ?? "nil")"
            )
            updateState { $0.phase = .failed; $0.error = error }
            throw error
        }

        updateState {
            $0.phase = .buffering
            $0.error = nil
            $0.currentTime = 0
            $0.duration = nil
        }

        if isRealImplementation {
            try await playWithRealPlayer(url: url)
        } else {
            try await playWithMockPlayer(url: url)
        }
    }

    public func pause() {
        guard state.phase == .playing else { return }

        if isRealImplementation {
            // player?.pause()
        }

        updateState { $0.phase = .paused }
        saveProgressNow()
    }

    public func resume() {
        guard state.phase == .paused else { return }

        if isRealImplementation {
            // player?.play()
        }

        updateState { $0.phase = .playing }
    }

    public func seek(to time: TimeInterval) async {
        if isRealImplementation {
            // player?.seek(to: CMTime(seconds: time, preferredTimescale: 600))
        }

        updateState { $0.currentTime = time }
    }

    public func stop() {
        saveProgressNow()
        stopPeriodicProgressSave()

        if isRealImplementation {
            // player?.stop()
        }

        player = nil
        updateState { $0 = PlaybackState() }
    }

    // MARK: - Video ID

    /// Sets the video ID for progress persistence.
    public func setVideoID(_ videoID: String?) {
        updateState { $0.videoID = videoID }
    }

    // MARK: - ijkplayer-specific Configuration

    /// Enable or disable hardware decoding (VideoToolbox).
    ///
    /// Hardware decoding is more power-efficient but may not support
    /// all codecs. Defaults to enabled.
    ///
    /// - Parameter enabled: Whether to use hardware decoding.
    public func setHardwareDecoding(_ enabled: Bool) {
        if isRealImplementation {
            // (player as? IJKMediaPlayback)?.shouldShowHudView = enabled
            // Configure VideoToolbox via ijkplayer options
        }
    }

    /// Set the maximum buffer size in bytes.
    ///
    /// - Parameter bytes: Maximum buffer size. Defaults to 15MB.
    public func setMaxBufferSize(_ bytes: Int) {
        if isRealImplementation {
            // Configure via ijkplayer options
        }
    }

    /// Set the number of decoder threads for software decoding.
    ///
    /// - Parameter threads: Number of threads. Defaults to 2.
    public func setDecoderThreads(_ threads: Int) {
        if isRealImplementation {
            // Configure via ijkplayer options
        }
    }

    // MARK: - Private Helpers

    private func playWithRealPlayer(url: URL) async throws {
        // Real implementation would:
        // 1. Create IJKFFOptions
        // 2. Initialize IJKFFMoviePlayerController
        // 3. Set up delegates for state changes
        // 4. Start playback

        // For now, simulate successful playback
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1s delay

        updateState {
            $0.phase = .playing
            $0.duration = 0 // Unknown until metadata loads
        }

        startPeriodicProgressSave()
    }

    private func playWithMockPlayer(url: URL) async throws {
        // Mock implementation: simulate playback behavior
        // This allows testing the protocol without the real framework

        // Simulate buffering delay
        try await Task.sleep(nanoseconds: 200_000_000) // 0.2s

        // Simulate metadata loading
        let mockDuration: TimeInterval = 120.0 // 2 minutes

        updateState {
            $0.phase = .playing
            $0.duration = mockDuration
        }

        // Start mock time progression
        startMockTimeProgression(duration: mockDuration)
        startPeriodicProgressSave()
    }

    private func startMockTimeProgression(duration: TimeInterval) {
        serializationQueue.async { [weak self] in
            guard let self else { return }

            // Simulate time progression
            let updateInterval: TimeInterval = 0.25
            let totalUpdates = Int(duration / updateInterval)

            Task {
                for i in 0..<totalUpdates {
                    try? await Task.sleep(nanoseconds: UInt64(updateInterval * 1_000_000_000))

                    let currentState = self.state
                    guard currentState.phase == .playing else { break }

                    let newTime = Double(i + 1) * updateInterval
                    self.updateState { $0.currentTime = newTime }

                    if newTime >= duration {
                        self.updateState { $0.phase = .ended }
                        break
                    }
                }
            }
        }
    }

    private func updateState(_ mutate: (inout PlaybackState) -> Void) {
        stateLock.lock()
        mutate(&_state)
        let snapshot = _state
        stateLock.unlock()
        delegate?.backend(self, didUpdateState: snapshot)
    }

    // MARK: - Progress Persistence

    private func startPeriodicProgressSave() {
        stopPeriodicProgressSave()
        let timer = DispatchSource.makeTimerSource(queue: serializationQueue)
        timer.schedule(
            deadline: .now() + progressSaveInterval,
            repeating: progressSaveInterval
        )
        timer.setEventHandler { [weak self] in
            self?.saveProgressNow()
        }
        timer.resume()
        progressSaveTimer = timer
    }

    private func stopPeriodicProgressSave() {
        progressSaveTimer?.cancel()
        progressSaveTimer = nil
    }

    private func saveProgressNow() {
        let currentState = state
        guard let videoID = currentState.videoID,
              let progressStore else { return }
        Task {
            try? await progressStore.save(
                videoID: videoID,
                currentTime: currentState.currentTime,
                duration: currentState.duration
            )
        }
    }
}

// MARK: - Sendable conformance

extension IJKPlayerBackend: @unchecked Sendable {}

// MARK: - Format Detection Helpers

public extension IJKPlayerBackend {
    /// Determine if a URL requires ijkplayer (formats not supported by AVPlayer).
    ///
    /// AVPlayer has limited support for:
    /// - RTMP streaming
    /// - FLV container
    /// - Some MKV variants
    /// - Certain codec combinations
    ///
    /// - Parameter url: The media URL to check.
    /// - Returns: `true` if ijkplayer is recommended for this URL.
    static func needsFFmpeg(for url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        let pathExtension = url.pathExtension.lowercased()

        // RTMP/RTSP always needs FFmpeg
        if scheme == "rtmp" || scheme == "rtsp" {
            return true
        }

        // FLV container
        if pathExtension == "flv" {
            return true
        }

        // MKV with certain codecs (simplified check)
        if pathExtension == "mkv" {
            return true
        }

        // HTTP-FLV live streams
        if scheme == "http" || scheme == "https" {
            if url.path.contains(".flv") || url.path.contains("live") {
                return true
            }
        }

        return false
    }
}
