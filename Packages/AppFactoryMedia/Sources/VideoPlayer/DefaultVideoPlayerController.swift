import Foundation
import PlaybackProgress
import VideoPlayerBackend

/// Default `VideoPlayerController` implementation.
///
/// Wires a `VideoPlayerBackend`, a `VideoPlayerConfig`, and an optional
/// `PlaybackProgressStore` together. The view only talks to this object;
/// it does not know about backends or persistence.
///
/// ## Thread safety
///
/// All mutable state is accessed on `queue`. The backend itself is
/// thread-safe (it manages its own serialization), so calling its
/// methods from any thread is fine.
public final class DefaultVideoPlayerController: VideoPlayerController, @unchecked Sendable {
    // MARK: - Properties

    /// The underlying backend. Exposed for `VideoPlayerView` to grab the
    /// `AVPlayer` out of an `AVPlayerBackend`.
    public let backend: any VideoPlayerBackend

    private let config: VideoPlayerConfig
    private let progressStore: PlaybackProgressStore?
    private let queue = DispatchQueue(label: "AppFactoryMedia.DefaultVideoPlayerController.serial")

    private var stateListeners: [@Sendable (PlaybackState) -> Void] = []
    private var currentVideoID: String?

    // MARK: - Init

    public init(
        backend: any VideoPlayerBackend,
        config: VideoPlayerConfig = VideoPlayerConfig(),
        progressStore: PlaybackProgressStore? = nil
    ) {
        self.backend = backend
        self.config = config
        self.progressStore = progressStore
    }

    // MARK: - VideoPlayerController

    public var state: PlaybackState {
        backend.state
    }

    public func load(url: URL, videoID: String?) async throws {
        let resolvedID = videoID ?? config.videoID
        queue.sync { self.currentVideoID = resolvedID }

        // Restore saved progress if available.
        var restoredTime: TimeInterval?
        if let resolvedID, let store = progressStore {
            if let saved = try await store.load(videoID: resolvedID) {
                restoredTime = saved.currentTime
            }
        }

        try await backend.play(url: url)

        // Seek to the restored position if we have one.
        if let restoredTime {
            await backend.seek(to: restoredTime)
        }
    }

    public func togglePlayPause() {
        switch backend.state.phase {
        case .playing:
            backend.pause()
        case .paused, .buffering:
            backend.resume()
        default:
            break
        }
    }

    public func seek(to time: TimeInterval) async {
        await backend.seek(to: time)
    }

    public func stop() {
        // Persist final position before stopping.
        let videoID = queue.sync { self.currentVideoID }
        if let videoID, let store = progressStore {
            let state = backend.state
            Task {
                try? await store.save(
                    videoID: videoID,
                    currentTime: state.currentTime,
                    duration: state.duration
                )
            }
        }
        backend.stop()
        queue.sync { self.currentVideoID = nil }
    }

    public func addStateListener(_ listener: @escaping @Sendable (PlaybackState) -> Void) {
        queue.sync {
            stateListeners.append(listener)
        }
    }
}
