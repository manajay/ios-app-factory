import Foundation
import Combine
import WebSocketKit
import VideoPreloader
import VideoPlayerBackend
import VideoPlayer

/// Video service — coordinates VideoPreloader and playback.
///
/// Demonstrates the media pipeline:
/// - VideoPreloader prefetches upcoming videos in the feed
/// - ChunkedDownloader handles large video files with range-based parallel download
/// - ContentAddressedStore deduplicates cached videos by content hash
/// - VideoPlayerBackend + VideoPlayerView render playback
final class VideoService {

    /// Preloader instance — manages download queue with priorities.
    let preloader: VideoPreloader

    /// In-memory player controllers for reuse across cells.
    private var playerControllers: [String: DefaultVideoPlayerController] = []

    init() {
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VideoCache", isDirectory: true)
        let config = PreloaderConfiguration(cacheDirectory: cacheDir)
        self.preloader = VideoPreloader(configuration: config)
    }

    /// Preload a batch of video URLs (called when feed loads).
    func preload(urls: [URL]) {
        // High priority for the next 2-3 videos, normal for the rest
        for (index, url) in urls.enumerated() {
            let priority: PreloadPriority = index < 3 ? .high : .normal
            preloader.preload(url: url, priority: priority)
        }
    }

    /// Get a cached local URL for a remote video (if already downloaded).
    func cachedURL(for url: URL) -> URL? {
        return preloader.cachedURL(for: url)
    }

    /// Cancel preloading for a specific URL.
    func cancelPreload(url: URL) {
        preloader.cancel(url: url)
    }

    /// Get or create a player controller for a video.
    func playerController(for videoID: String, url: URL) -> DefaultVideoPlayerController {
        if let existing = playerControllers[videoID] {
            return existing
        }
        let backend = AVPlayerBackend()
        let config = VideoPlayerConfig()
        let controller = DefaultVideoPlayerController(backend: backend, config: config)
        playerControllers[videoID] = controller

        // Start loading from cache or remote
        if let cachedURL = cachedURL(for: url) {
            Task {
                try? await controller.load(url: cachedURL, videoID: videoID)
            }
        } else {
            Task {
                try? await controller.load(url: url, videoID: videoID)
            }
        }

        return controller
    }

    /// Release a player controller when cell scrolls off screen.
    func releasePlayer(for videoID: String) {
        playerControllers[videoID]?.pause()
        playerControllers.removeValue(forKey: videoID)
    }
}
