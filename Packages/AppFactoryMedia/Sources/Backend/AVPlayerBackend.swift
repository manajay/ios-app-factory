import AVFoundation
import Foundation
import PlaybackProgress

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

    public weak var delegate: (any VideoPlayerBackendDelegate)?

    // MARK: - Init / Deinit

    public init(player: AVPlayer = AVPlayer()) {
        self.player = player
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

        let asset = AVURLAsset(url: url)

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

        // Begin playback.
        player.play()
        updateState { $0.phase = .playing }
    }

    public func pause() {
        // Only pause if we have a loaded item; otherwise it's a no-op.
        guard player.currentItem != nil else { return }
        player.pause()
        updateState { $0.phase = .paused }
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
        player.pause()
        player.replaceCurrentItem(with: nil)
        updateState {
            $0 = PlaybackState()
        }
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
            self?.updateState { $0.phase = .ended }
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
}

// MARK: - Sendable conformance

extension AVPlayerBackend: @unchecked Sendable {}
