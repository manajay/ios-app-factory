import Foundation
import PlaybackProgress

/// Delegate protocol for receiving playback state changes.
///
/// All methods are called on an unspecified queue; implementations must
/// dispatch to the main queue if they need to update UI.
public protocol VideoPlayerBackendDelegate: AnyObject, Sendable {
    /// Called whenever the backend's `state` changes.
    func backend(_ backend: any VideoPlayerBackend, didUpdateState state: PlaybackState)
}

/// A pluggable video playback backend.
///
/// The protocol intentionally hides the underlying engine (AVPlayer,
/// ijkplayer, …) so the UI layer can remain agnostic. Implementations are
/// expected to be reference types; the protocol is `@unchecked Sendable`
/// because concrete backends manage their own thread-safety.
///
/// ## Lifecycle
///
/// 1. Construct the backend (inject dependencies via the initializer).
/// 2. Assign a `delegate` to receive state updates.
/// 3. Call `play(url:)` to load and start playback.
/// 4. Use `pause()`, `resume()`, `seek(to:)` to control playback.
/// 5. Call `stop()` to release resources when the view disappears.
public protocol VideoPlayerBackend: AnyObject, Sendable {
    /// The current playback state. Always safe to read from any thread.
    var state: PlaybackState { get }

    /// Current playback position in seconds. Mirrors `state.currentTime`
    /// but is provided as a convenience for high-frequency polling (e.g.
    /// UI time labels).
    var currentTime: TimeInterval { get }

    /// Duration of the loaded asset in seconds, or `nil` if unknown.
    var duration: TimeInterval? { get }

    /// Delegate for state change notifications.
    var delegate: (any VideoPlayerBackendDelegate)? { get set }

    /// Load the asset at `url` and begin playback.
    ///
    /// - Parameter url: A remote or local URL pointing to a playable asset.
    /// - Throws: `PlaybackError` if the URL is invalid or the asset cannot
    ///   be played.
    func play(url: URL) async throws

    /// Pause playback at the current position. No-op when already paused.
    func pause()

    /// Resume playback after a `pause()`. No-op when already playing.
    func resume()

    /// Seek to the given time (in seconds from the start).
    ///
    /// The call is asynchronous because some backends need to buffer before
    /// the new position is ready. The returned future resolves when the
    /// backend has actually reached the target time.
    ///
    /// - Parameter time: Target time in seconds.
    func seek(to time: TimeInterval) async

    /// Stop playback and release decoder resources. The backend can be
    /// reused by calling `play(url:)` again.
    func stop()
}

// MARK: - Default implementations

public extension VideoPlayerBackend {
    var currentTime: TimeInterval { state.currentTime }
    var duration: TimeInterval? { state.duration }
}
