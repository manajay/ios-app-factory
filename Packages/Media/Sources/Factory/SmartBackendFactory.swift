import Foundation
import VideoPlayerBackend

/// Describes the runtime environment the app is executing in.
public enum PlayerEnvironment: Sendable, Equatable {
    /// Running inside the iOS Simulator.
    case simulator
    /// Running on a physical device.
    case device
}

/// Backend selection strategy for the factory.
public enum BackendSelection: Sendable, Equatable {
    /// Always use AVPlayer regardless of format.
    case avplayer

    /// Always use ijkplayer (if available).
    case ijkplayer

    /// Automatically select based on format and environment.
    /// - Simulator: AVPlayer
    /// - Device: AVPlayer for standard formats, ijkplayer for special formats
    case auto
}

/// Factory protocol for creating `VideoPlayerBackend` instances.
///
/// Abstracting the factory behind a protocol lets tests inject a stub
/// backend and lets future phases swap in ijkplayer without touching
/// call sites.
public protocol VideoPlayerBackendFactory: Sendable {
    /// Create a new backend instance.
    func createBackend() -> any VideoPlayerBackend

    /// Create a backend instance optimized for the given URL.
    ///
    /// This method considers the URL's format and the runtime environment
    /// to select the most appropriate backend.
    ///
    /// - Parameter url: The media URL to play.
    /// - Returns: A backend instance suitable for the URL.
    func createBackend(for url: URL) -> any VideoPlayerBackend

    /// The environment the factory detected at construction time.
    var environment: PlayerEnvironment { get }
}

/// Environment-aware factory with format-based routing.
///
/// The factory implements the Phase 3 routing strategy:
///
/// | Environment | Format | Backend |
/// |-------------|--------|---------|
/// | Simulator | Any | AVPlayerBackend |
/// | Device | Standard (H.264/H.265 + MP4/HLS) | AVPlayerBackend |
/// | Device | Special (MKV/FLV/RTMP) | IJKPlayerBackend |
///
/// ## Standard vs Special Formats
///
/// **Standard formats** (AVPlayer handles well):
/// - MP4, MOV, M4V containers
/// - HLS (.m3u8)
/// - HTTP progressive download
/// - H.264, H.265, AAC codecs
///
/// **Special formats** (need ijkplayer):
/// - MKV container (certain codec combinations)
/// - FLV container
/// - RTMP streaming
/// - RTSP streaming
/// - HTTP-FLV live streams
///
/// The environment detection is injected via the `environmentProvider`
/// closure so tests can override it without spinning up a simulator.
public final class SmartBackendFactory: VideoPlayerBackendFactory {
    public let environment: PlayerEnvironment

    /// The backend selection strategy.
    public let selection: BackendSelection

    private let environmentProvider: @Sendable () -> PlayerEnvironment

    /// Create a factory that auto-detects the environment and uses auto selection.
    public convenience init() {
        self.init(
            environmentProvider: Self.defaultEnvironmentProvider,
            selection: .auto
        )
    }

    /// Create a factory with explicit configuration.
    ///
    /// - Parameters:
    ///   - environmentProvider: Closure that returns the current environment.
    ///   - selection: Backend selection strategy. Defaults to `.auto`.
    public init(
        environmentProvider: @escaping @Sendable () -> PlayerEnvironment,
        selection: BackendSelection = .auto
    ) {
        self.environmentProvider = environmentProvider
        self.environment = environmentProvider()
        self.selection = selection
    }

    public func createBackend() -> any VideoPlayerBackend {
        // Default: create AVPlayer backend
        return AVPlayerBackend()
    }

    public func createBackend(for url: URL) -> any VideoPlayerBackend {
        switch selection {
        case .avplayer:
            return AVPlayerBackend()

        case .ijkplayer:
            // Use runtime environment detection
            switch environment {
            case .simulator:
                // ijkplayer not available on simulator, fall back to AVPlayer
                return AVPlayerBackend()
            case .device:
                // Use real ijkplayer when IJKMediaFramework is available
                return IJKPlayerBackend(useRealPlayer: IJKPlayerBackend.isFrameworkAvailable)
            }

        case .auto:
            return selectBackend(for: url)
        }
    }

    // MARK: - Backend Selection Logic

    private func selectBackend(for url: URL) -> any VideoPlayerBackend {
        // Use runtime environment detection, not compile-time
        switch environment {
        case .simulator:
            // Simulator: always use AVPlayer for stability
            return AVPlayerBackend()
        case .device:
            // Device: check if format needs FFmpeg
            if IJKPlayerBackend.needsFFmpeg(for: url) {
                return IJKPlayerBackend(useRealPlayer: IJKPlayerBackend.isFrameworkAvailable)
            } else {
                return AVPlayerBackend()
            }
        }
    }

    // MARK: - Default Detection

    private static let defaultEnvironmentProvider: @Sendable () -> PlayerEnvironment = {
        #if targetEnvironment(simulator)
        return .simulator
        #else
        return .device
        #endif
    }
}
