import Foundation
import PlaybackProgress

/// High-level controller that the UI talks to.
///
/// `VideoPlayerController` hides the backend from the view. A concrete
/// implementation wires a `VideoPlayerBackend`, a `PlaybackProgressStore`,
/// and a `VideoPlayerConfig` together so the view only needs to call
/// high-level methods like `load(url:)` or `togglePlayPause()`.
public protocol VideoPlayerController: AnyObject, Sendable {
    /// Current state snapshot.
    var state: PlaybackState { get }

    /// Load a video and (optionally) restore its saved progress.
    ///
    /// - Parameters:
    ///   - url: The video URL.
    ///   - videoID: Stable identifier used to key progress persistence.
    ///     When `nil`, the `videoID` from the config is used; if that is
    ///     also `nil`, progress is not restored.
    func load(url: URL, videoID: String?) async throws

    /// Toggle between play and pause.
    func togglePlayPause()

    /// Seek to a specific time in seconds.
    func seek(to time: TimeInterval) async

    /// Stop playback and release decoder resources.
    func stop()

    /// Register a listener for state changes.
    func addStateListener(_ listener: @escaping @Sendable (PlaybackState) -> Void)
}
