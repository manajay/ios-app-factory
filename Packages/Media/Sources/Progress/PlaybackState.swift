import Foundation

/// Represents the current playback state of a video.
///
/// `PlaybackState` is a value type that captures everything a caller needs to
/// know about where a video is and what it is doing. It is `Sendable` so it
/// can be safely passed across actor boundaries (e.g. from a backend actor to
/// the UI thread).
public struct PlaybackState: Equatable, Sendable, Codable {
    /// Discrete playback phases.
    public enum Phase: String, Codable, Sendable, Equatable {
        /// No media has been loaded yet.
        case idle
        /// The asset is being loaded / buffered.
        case buffering
        /// Media is actively playing.
        case playing
        /// Playback is paused.
        case paused
        /// Playback reached the end of the asset.
        case ended
        /// An error halted playback.
        case failed
    }

    /// Current phase.
    public var phase: Phase

    /// Current playback position in seconds.
    public var currentTime: TimeInterval

    /// Total duration of the loaded asset in seconds. `nil` until known
    /// (e.g. live streams, or before the asset has been probed).
    public var duration: TimeInterval?

    /// Most recent error, if `phase == .failed`.
    public var error: PlaybackError?

    /// A stable identifier for the currently loaded video, used by the
    /// progress store to key saved positions. `nil` when no asset is loaded.
    public var videoID: String?

    public init(
        phase: Phase = .idle,
        currentTime: TimeInterval = 0,
        duration: TimeInterval? = nil,
        error: PlaybackError? = nil,
        videoID: String? = nil
    ) {
        self.phase = phase
        self.currentTime = currentTime
        self.duration = duration
        self.error = error
        self.videoID = videoID
    }

    /// Normalized progress in the `[0, 1]` range, or `nil` when the duration
    /// is unknown or zero.
    public var progress: Double? {
        guard let duration, duration > 0 else { return nil }
        return min(max(currentTime / duration, 0), 1)
    }
}

/// Errors surfaced by `VideoPlayerBackend` implementations.
public struct PlaybackError: Error, Equatable, Sendable, Codable {
    public let code: Code
    public let message: String
    public let underlyingDescription: String?

    public enum Code: String, Codable, Sendable, Equatable {
        case invalidURL
        case assetNotPlayable
        case decodingFailed
        case networkFailure
        case interrupted
        case unknown
    }

    public init(code: Code, message: String, underlyingDescription: String? = nil) {
        self.code = code
        self.message = message
        self.underlyingDescription = underlyingDescription
    }
}
