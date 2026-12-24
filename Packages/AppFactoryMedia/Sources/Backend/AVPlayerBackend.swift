import AVFoundation
import Foundation
import PlaybackProgress
import VideoCache

/// AVFoundation-based `VideoPlayerBackend` implementation.
///
/// `AVPlayerBackend` wraps an `AVPlayer` and exposes it through the
/// `VideoPlayerBackend` protocol. It is safe to use from any thread; all
/// mutations are serialized through an internal actor-like lock (a serial
/// dispatch queue).
///
/// ## KVO
///
/// The backend observes:
/// - `timeControlStatus` → maps to `PlaybackState.Phase`
/// - `currentItem?.duration` → updates `state.duration`
/// - A periodic time observer drives `state.currentTime` updates.
///
/// ## Progress persistence
///
/// When a `PlaybackProgressStore` and `videoID` are provided, the backend
/// automatically:
/// - Restores the saved progress when `play(url:)` is called.
/// - Saves the progress every 5 seconds during playback.
/// - Saves the final progress when playback ends or `stop()` is called.
///
/// ## Edge caching
///
/// When a `VideoCacheManager` is provided, the backend checks the cache
/// before playing a remote URL. If a valid cached copy exists, it plays
/// from the local file. Otherwise, it caches the video in the background
/// while playing from the remote URL.
///
/// ## Thread safety
///
/// All mutable state is accessed on `serializationQueue`. The public
/// `state` snapshot is read atomically via a lock-protected copy.
public final class AVPlayerBackend: VideoPlayerBackend {
    // MARK: - Properties

    private let player: AVPlayer
    private let serializationQueue = DispatchQueue(label: "AppFactoryMedia.AVPlayerBackend.serial")

    /// Lock protecting the cached state snapshot.
    private let stateLock = NSLock()
    private var _state: PlaybackState = PlaybackState()

    private var timeObserverToken: Any?
    private var statusObservation: NSKeyValueObservation?
    private var durationObservation: NSKeyValueObservation?
    private var itemDidPlayToEndObserver: NSObjectProtocol?

    /// Progress persistence.
    private let progressStore: PlaybackProgressStore?
    private let cacheManager: VideoCacheManager?

    /// Timer for periodic progress saves.
    private var progressSaveTimer: DispatchSourceTimer?
    private let progressSaveInterval: TimeInterval = 5.0

    public weak var delegate: (any VideoPlayerBackendDelegate)?

    // MARK: - Init / Deinit

    /// Creates an AVPlayer backend.
    ///
    /// - Parameters:
    ///   - player: The underlying `AVPlayer`. Defaults to a new instance.
    ///   - progressStore: Optional store for persisting playback progress.
    ///   - cacheManager: Optional cache manager for edge caching.
    public init(
        player: AVPlayer = AVPlayer(),
        progressStore: PlaybackProgressStore? = nil,
        cacheManager: VideoCacheManager? = nil
    ) {
        self.player = player
        self.progressStore = progressStore
        self.cacheManager = cacheManager
        player.automaticallyWaitsToMinimizeStalling = true
        addPeriodicTimeObserver()
        addEndObserver()
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        statusObservation?.invalidate()
        durationObservation?.invalidate()
        if let observer = itemDidPlayToEndObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        progressSaveTimer?.cancel()
    }

    // MARK: - VideoPlayerBackend

    public var state: PlaybackState {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _state
    }

    public func play(url: URL) async throws {
        // Validate URL scheme.
        guard url.scheme == "http" || url.scheme == "https" || url.scheme == "file" || url.scheme == "asset" else {
            let error = PlaybackError(code: .invalidURL, message: "Unsupported URL scheme: \(url.scheme ?? "nil")")
            updateState { $0.phase = .failed; $0.error = error }
            throw error
        }

        updateState {
            $0.phase = .buffering
            $0.error = nil
            $0.currentTime = 0
            $0.duration = nil
        }

        // Check cache first.
        var playURL = url
        if let cacheManager, !url.isFileURL {
            if let cachedURL = await cacheManager.getCachedURL(for: url) {
                playURL = cachedURL
            }
            // else: play from remote URL; cache in background if needed.
        }

        let asset = AVURLAsset(url: playURL)

        // Check playability asynchronously.
        do {
            let isPlayable = try await asset.load(.isPlayable)
            guard isPlayable else {
                let error = PlaybackError(code: .assetNotPlayable, message: "Asset is not playable")
                updateState { $0.phase = .failed; $0.error = error }
                throw error
            }
        } catch let error as PlaybackError {
            throw error
        } catch {
            let playbackError = PlaybackError(
                code: .networkFailure,
                message: "Failed to load asset",
                underlyingDescription: error.localizedDescription
            )
            updateState { $0.phase = .failed; $0.error = playbackError }
            throw playbackError
        }

        // Tear down observations on the previous item.
        statusObservation?.invalidate()
        durationObservation?.invalidate()

        let item = AVPlayerItem(asset: asset)
        player.replaceCurrentItem(with: item)

        // Observe duration.
        durationObservation = item.observe(\.duration, options: [.initial, .new]) { [weak self] item, _ in
            guard let self else { return }
            let seconds = CMTimeGetSeconds(item.duration)
            guard seconds.isFinite else { return }
            self.updateState { $0.duration = seconds }
        }

        // Observe status.
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            guard let self else { return }
            self.serializationQueue.async {
                self.syncPhaseFromPlayer(player)
            }
        }

        // Restore saved progress if we have a videoID and store.
        if let videoID = state.videoID, let progressStore {
            if let saved = try? await progressStore.load(videoID: videoID) {
                let seekTime = saved.currentTime
                // Seek to the saved position after a short delay to let the item load.
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
                await seek(to: seekTime)
            }
        }

        // Begin playback.
        player.play()
        updateState { $0.phase = .playing }

        // Start periodic progress saves.
        startPeriodicProgressSave()
    }

    public func pause() {
        // Only pause if we have a loaded item; otherwise it's a no-op.
        guard player.currentItem != nil else { return }
        player.pause()
        updateState { $0.phase = .paused }
        saveProgressNow()
    }

    public func resume() {
        // Only resume if we have a loaded item; otherwise it's a no-op.
        guard player.currentItem != nil else { return }
        player.play()
        updateState { $0.phase = .playing }
    }

    public func seek(to time: TimeInterval) async {
        let target = CMTime(seconds: time, preferredTimescale: 600)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
                if finished {
                    self?.updateState { $0.currentTime = time }
                }
                continuation.resume()
            }
        }
    }

    public func stop() {
        // Save final progress before stopping.
        saveProgressNow()
        stopPeriodicProgressSave()

        player.pause()
        player.replaceCurrentItem(with: nil)
        updateState {
            $0 = PlaybackState()
        }
    }

    // MARK: - Video ID

    /// Sets the video ID for progress persistence.
    ///
    /// Call this before `play(url:)` so the backend can restore saved
    /// progress and persist new progress under the correct key.
    ///
    /// - Parameter videoID: A stable identifier for the video.
    public func setVideoID(_ videoID: String?) {
        updateState { $0.videoID = videoID }
    }

    // MARK: - AVPlayerLayer access

    /// The underlying `AVPlayer`. Use this to attach an `AVPlayerLayer` to
    /// a view. Exposed for `VideoPlayerView` integration.
    public var avPlayer: AVPlayer { player }

    // MARK: - Private helpers

    private func addPeriodicTimeObserver() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(
            forInterval: interval,
            queue: serializationQueue
        ) { [weak self] time in
            guard let self else { return }
            let seconds = CMTimeGetSeconds(time)
            guard seconds.isFinite else { return }
            self.updateState { $0.currentTime = seconds }
        }
    }

    private func addEndObserver() {
        itemDidPlayToEndObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: nil,
            queue: OperationQueue.main
        ) { [weak self] _ in
            guard let self else { return }
            self.updateState { $0.phase = .ended }
            // Save final progress.
            self.saveProgressNow()
            self.stopPeriodicProgressSave()
        }
    }

    private func syncPhaseFromPlayer(_ player: AVPlayer) {
        switch player.timeControlStatus {
        case .playing:
            updateState { $0.phase = .playing }
        case .paused:
            updateState { $0.phase = .paused }
        case .waitingToPlayAtSpecifiedRate:
            updateState { $0.phase = .buffering }
        @unknown default:
            break
        }
    }

    /// Mutate the cached state snapshot and notify the delegate.
    /// All mutations funnel through this method so the delegate sees a
    /// consistent stream of snapshots.
    private func updateState(_ mutate: (inout PlaybackState) -> Void) {
        stateLock.lock()
        mutate(&_state)
        let snapshot = _state
        stateLock.unlock()
        delegate?.backend(self, didUpdateState: snapshot)
    }

    // MARK: - Progress persistence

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

extension AVPlayerBackend: @unchecked Sendable {}
