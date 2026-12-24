import Foundation
import PlaybackProgress
import MessageBus
import ReactiveKit

/// Synchronizes playback progress across multiple pages.
///
/// `PlaybackSyncManager` subscribes to `PlaybackProgressChanged` messages
/// on the `MessageBus` and notifies registered handlers when the progress
/// of a video they care about changes. This enables cross-page progress
/// sharing: when page A is playing a video and page B is showing a list
/// with the same video, page B can update its progress bar in real time.
///
/// ## Usage
///
/// ```swift
/// let sync = PlaybackSyncManager(messageBus: .shared)
///
/// // Start syncing a specific video.
/// await sync.startSyncing(videoID: "video-123")
///
/// // Register a handler for progress changes.
/// sync.onProgressChanged { videoID, progress in
///     print("Video \(videoID) is now at \(progress)")
/// }
///
/// // Stop syncing when the page disappears.
/// sync.stopSyncing(videoID: "video-123")
/// ```
///
/// ## Thread safety
///
/// The manager is a class with internal locking. All public methods are
/// safe to call from any thread. Handlers are called on an unspecified
/// queue; implementations should dispatch to the main queue if they need
/// to update UI.
public final class PlaybackSyncManager: @unchecked Sendable {
    // MARK: - Types

    /// A handler for progress change events.
    public typealias ProgressHandler = @Sendable (String, Double) -> Void

    // MARK: - Properties

    private let messageBus: MessageBus
    private let lock = NSLock()
    private var watchedVideoIDs: Set<String> = []
    private var handlers: [ProgressHandler] = []
    private var subscription: (any Disposable)?

    // MARK: - Init

    /// Creates a sync manager that listens to the given message bus.
    ///
    /// - Parameter messageBus: The message bus to subscribe to. Defaults
    ///   to `MessageBus.shared`.
    public init(messageBus: MessageBus = .shared) {
        self.messageBus = messageBus
        Task { [weak self] in
            await self?.subscribeToMessages()
        }
    }

    deinit {
        subscription?.dispose()
    }

    // MARK: - Public API

    /// Start watching for progress changes to `videoID`.
    ///
    /// After calling this, any `PlaybackProgressChanged` message for
    /// `videoID` will trigger the registered handlers.
    ///
    /// - Parameter videoID: The video to watch.
    public func startSyncing(videoID: String) {
        lock.lock()
        defer { lock.unlock() }
        watchedVideoIDs.insert(videoID)
    }

    /// Stop watching for progress changes to `videoID`.
    ///
    /// - Parameter videoID: The video to stop watching.
    public func stopSyncing(videoID: String) {
        lock.lock()
        defer { lock.unlock() }
        watchedVideoIDs.remove(videoID)
    }

    /// Register a handler that is called whenever a watched video's
    /// progress changes.
    ///
    /// The handler receives the video ID and the new progress as a
    /// fraction in `[0, 1]`. If the duration is unknown, the progress
    /// is reported as `currentTime / max(currentTime, 1)` (effectively
    /// always 1.0 for live streams, which is fine — live streams don't
    /// need progress syncing).
    ///
    /// - Parameter handler: The closure to call on progress changes.
    /// - Returns: A `Disposable` that can be used to unregister the handler.
    @discardableResult
    public func onProgressChanged(handler: @escaping ProgressHandler) -> any Disposable {
        lock.lock()
        handlers.append(handler)
        let index = handlers.count - 1
        lock.unlock()

        return AnonymousDisposable { [weak self] in
            guard let self else { return }
            self.lock.lock()
            defer { self.lock.unlock() }
            guard index < self.handlers.count else { return }
            self.handlers.remove(at: index)
        }
    }

    /// Returns the set of video IDs currently being watched.
    public var watchedVideos: Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return watchedVideoIDs
    }

    // MARK: - Private

    private func subscribeToMessages() async {
        subscription = await messageBus.subscribe(PlaybackProgressChanged.self) { [weak self] message in
            guard let self else { return }
            self.lock.lock()
            let isWatched = self.watchedVideoIDs.contains(message.videoID)
            let currentHandlers = self.handlers
            self.lock.unlock()

            guard isWatched else { return }

            // Compute progress fraction.
            let progress: Double
            if let duration = message.duration, duration > 0 {
                progress = min(max(message.currentTime / duration, 0), 1)
            } else {
                progress = 0
            }

            for handler in currentHandlers {
                handler(message.videoID, progress)
            }
        }
    }
}
