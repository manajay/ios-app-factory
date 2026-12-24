import Foundation

/// Configuration options for `VideoPlayerView`.
///
/// The config is a value type so callers can build it up fluently and pass
/// it to the view at construction time. All fields have sensible defaults
/// so a bare `VideoPlayerConfig()` is enough for most cases.
public struct VideoPlayerConfig: Sendable, Equatable {
    /// How the video content is scaled within the view bounds.
    public enum ScalingMode: Sendable, Equatable {
        /// Preserve aspect ratio; letterbox or pillarbox if needed.
        case aspectFit
        /// Preserve aspect ratio; crop to fill the view bounds.
        case aspectFill
        /// Stretch to fill the view bounds, ignoring aspect ratio.
        case resize
        /// Preserve aspect ratio; letterbox with no scaling.
        case aspectFillNoCrop
    }

    /// Whether playback should start automatically once the asset is
    /// loaded. Defaults to `true`.
    public var autoplay: Bool

    /// Whether the video should loop when it reaches the end.
    /// Defaults to `false`.
    public var loop: Bool

    /// Initial volume in the range `[0, 1]`. Defaults to `1`.
    public var initialVolume: Float

    /// Whether the audio is muted. Defaults to `false`.
    public var muted: Bool

    /// Content scaling mode. Defaults to `.aspectFit`.
    public var scalingMode: ScalingMode

    /// An optional video identifier used by `PlaybackProgressStore` to
    /// save and restore the playback position. When `nil`, progress is
    /// not persisted.
    public var videoID: String?

    public init(
        autoplay: Bool = true,
        loop: Bool = false,
        initialVolume: Float = 1,
        muted: Bool = false,
        scalingMode: ScalingMode = .aspectFit,
        videoID: String? = nil
    ) {
        self.autoplay = autoplay
        self.loop = loop
        self.initialVolume = min(max(initialVolume, 0), 1)
        self.muted = muted
        self.scalingMode = scalingMode
        self.videoID = videoID
    }
}
