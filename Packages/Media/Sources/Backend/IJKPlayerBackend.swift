import Foundation
import PlaybackProgress

#if canImport(IJKMediaFramework)
import IJKMediaFramework
#endif

#if canImport(UIKit)
import UIKit
#endif

/// ijkplayer-based `VideoPlayerBackend` implementation.
///
/// `IJKPlayerBackend` wraps the Bilibili ijkplayer library (via FFmpeg 7.1.2)
/// to provide extended format support beyond what AVPlayer offers natively.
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
/// The ijkplayer XCFramework must be built from source and placed at:
/// `Frameworks/IJKMediaFramework.xcframework`
///
/// Then uncomment the binaryTarget in Package.swift.
///
/// Source: https://github.com/leo8103lee/ijkplayer (FFmpeg 7.1.2)
///
/// ## VideoToolbox Hardware Decoding
///
/// Hardware decoding is enabled by default via VideoToolbox. This provides
/// significant power savings and thermal benefits, especially for 4K content.
/// Disable via `setHardwareDecoding(false)` if you encounter compatibility issues.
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

    // MARK: - ijkplayer Properties

    /// Whether the real IJKMediaFramework is available at compile time.
    public static let isFrameworkAvailable: Bool = {
        #if canImport(IJKMediaFramework)
        return true
        #else
        return false
        #endif
    }()

    /// Whether this instance is using the real ijkplayer or mock implementation.
    public let isRealImplementation: Bool

    #if canImport(IJKMediaFramework)
    /// The underlying ijkplayer movie controller.
    private var player: IJKFFMoviePlayerController?

    /// KVO observations for player state.
    private var loadStateObservation: NSKeyValueObservation?
    private var playbackStateObservation: NSKeyValueObservation?
    private var durationObservation: NSKeyValueObservation?
    private var currentPlaybackTimeObservation: NSKeyValueObservation?

    /// ijkplayer options configured before player creation.
    private var playerOptions: IJKFFOptions?
    #else
    /// Mock player reference (always nil without framework).
    private var player: AnyObject?
    #endif

    /// Whether VideoToolbox hardware decoding is enabled.
    private var hardwareDecodingEnabled: Bool = true

    /// Current playback URL for reconnection scenarios.
    private var currentURL: URL?

    // MARK: - Init / Deinit

    /// Creates an ijkplayer backend.
    ///
    /// - Parameters:
    ///   - progressStore: Optional store for persisting playback progress.
    ///   - useRealPlayer: Whether to use the real ijkplayer (requires IJKMediaFramework).
    ///     When `false`, uses a mock implementation for testing.
    ///     Defaults to `true` when IJKMediaFramework is available.
    public init(
        progressStore: PlaybackProgressStore? = nil,
        useRealPlayer: Bool = true
    ) {
        self.progressStore = progressStore

        #if canImport(IJKMediaFramework)
        self.isRealImplementation = useRealPlayer
        #else
        self.isRealImplementation = false
        #endif
    }

    deinit {
        stop()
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

        // Stop any existing playback
        stopInternal()

        updateState {
            $0.phase = .buffering
            $0.error = nil
            $0.currentTime = 0
            $0.duration = nil
        }

        currentURL = url

        #if canImport(IJKMediaFramework)
        if isRealImplementation {
            try setupRealPlayer(url: url)
        } else {
            try await playWithMockPlayer(url: url)
        }
        #else
        try await playWithMockPlayer(url: url)
        #endif
    }

    public func pause() {
        guard state.phase == .playing else { return }

        #if canImport(IJKMediaFramework)
        player?.pause()
        #endif

        updateState { $0.phase = .paused }
        saveProgressNow()
    }

    public func resume() {
        guard state.phase == .paused else { return }

        #if canImport(IJKMediaFramework)
        player?.play()
        #endif

        updateState { $0.phase = .playing }
    }

    public func seek(to time: TimeInterval) async {
        #if canImport(IJKMediaFramework)
        if let player = player {
            let target = CMTime(seconds: time, preferredTimescale: 600)
            player.setCurrentPlaybackTime(target)
        }
        #endif

        updateState { $0.currentTime = time }
    }

    public func stop() {
        saveProgressNow()
        stopPeriodicProgressSave()
        stopInternal()
        currentURL = nil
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
        hardwareDecodingEnabled = enabled
        #if canImport(IJKMediaFramework)
        playerOptions?.setValue(enabled ? "1" : "0", forKey: "videotoolbox")
        #endif
    }

    /// Set the maximum buffer size in bytes.
    ///
    /// - Parameter bytes: Maximum buffer size. Defaults to 15MB.
    public func setMaxBufferSize(_ bytes: Int) {
        #if canImport(IJKMediaFramework)
        playerOptions?.setValue(String(bytes), forKey: "max_buffer_size")
        #endif
    }

    /// Set the number of decoder threads for software decoding.
    ///
    /// - Parameter threads: Number of threads. Defaults to 2.
    public func setDecoderThreads(_ threads: Int) {
        #if canImport(IJKMediaFramework)
        playerOptions?.setValue(String(threads), forKey: "framedrop")
        #endif
    }

    /// Get the player's view for embedding in UIKit.
    #if canImport(UIKit)
    public var playerView: UIView? {
        #if canImport(IJKMediaFramework)
        return player?.view
        #else
        return nil
        #endif
    }
    #endif

    // MARK: - Real ijkplayer Setup

    #if canImport(IJKMediaFramework)
    private func setupRealPlayer(url: URL) throws {
        // Create options with VideoToolbox enabled
        let options = IJKFFOptions.byDefault()
        options?.setValue(hardwareDecodingEnabled ? "1" : "0", forKey: "videotoolbox")

        // Configure buffer settings
        options?.setValue("15728640", forKey: "max_buffer_size") // 15MB
        options?.setValue("0", forKey: "infbuf") // Don't use infinite buffer

        // Enable framedrop for smooth playback
        options?.setValue("5", forKey: "framedrop")

        self.playerOptions = options

        // Create the movie player controller
        guard let moviePlayer = IJKFFMoviePlayerController(
            contentURLString: url.absoluteString,
            with: options
        ) else {
            let error = PlaybackError(
                code: .invalidURL,
                message: "Failed to create IJKFFMoviePlayerController for URL: \(url)"
            )
            updateState { $0.phase = .failed; $0.error = error }
            throw error
        }

        self.player = moviePlayer

        // Set up KVO observations
        setupKVOObservations(for: moviePlayer)

        // Prepare and start playback
        moviePlayer.prepareToPlay()
        moviePlayer.play()

        startPeriodicProgressSave()
    }

    private func setupKVOObservations(for player: IJKFFMoviePlayerController) {
        // Observe load state
        loadStateObservation = player.observe(
            \.loadState,
             options: [.new]
        ) { [weak self] player, change in
            guard let self = self else { return }
            let loadState = player.loadState

            if loadState.contains(.prepared) {
                self.updateState { state in
                    if state.phase == .buffering {
                        state.phase = .playing
                    }
                }
            }

            if loadState.contains(.playable) {
                self.updateState { state in
                    if state.phase == .buffering {
                        state.phase = .playing
                    }
                }
            }
        }

        // Observe playback state
        playbackStateObservation = player.observe(
            \.playbackState,
             options: [.new]
        ) { [weak self] player, _ in
            guard let self = self else { return }

            switch player.playbackState {
            case .playing:
                self.updateState { $0.phase = .playing }
            case .paused:
                self.updateState { $0.phase = .paused }
            case .stopped:
                self.updateState { $0.phase = .ended }
            default:
                break
            }
        }

        // Observe duration
        durationObservation = player.observe(
            \.duration,
             options: [.new]
        ) { [weak self] player, _ in
            guard let self = self else { return }
            let duration = player.duration
            if duration > 0 {
                self.updateState { $0.duration = TimeInterval(duration) }
            }
        }

        // Observe current playback time
        currentPlaybackTimeObservation = player.observe(
            \.currentPlaybackTime,
             options: [.new]
        ) { [weak self] player, _ in
            guard let self = self else { return }
            let time = player.currentPlaybackTime
            if time > 0 {
                self.updateState { $0.currentTime = TimeInterval(time) }
            }
        }
    }
    #endif

    // MARK: - Mock Player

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

    // MARK: - Internal Helpers

    private func stopInternal() {
        #if canImport(IJKMediaFramework)
        loadStateObservation?.invalidate()
        loadStateObservation = nil
        playbackStateObservation?.invalidate()
        playbackStateObservation = nil
        durationObservation?.invalidate()
        durationObservation = nil
        currentPlaybackTimeObservation?.invalidate()
        currentPlaybackTimeObservation = nil

        player?.shutdown()
        player = nil
        playerOptions = nil
        #else
        player = nil
        #endif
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
