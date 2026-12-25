#if canImport(UIKit)
import UIKit
import SwipeKit
import DI
import VideoPlayer
import VideoPlayerBackend

/// Feed cell — displays a single video with playback controls.
///
/// Demonstrates:
/// - SwipeContentCell protocol for SwipeKit integration
/// - VideoPlayerView + VideoPlayerBackend for playback
/// - Lifecycle management: play on swipeIn, pause on swipeOut
final class FeedCell: UIView, SwipeContentCell {

    // MARK: - SwipeContentCell

    var contentView: UIView { self }

    private var playerView: VideoPlayerView?
    private var overlayView: UILabel!
    private var currentVideoID: String?

    func bindData(_ data: SwipeItemData) {
        guard let videoURLString: String = data.value(forKey: "videoURL"),
              let videoURL = URL(string: videoURLString) else { return }

        let videoID = data.id
        currentVideoID = videoID

        // Get player controller from VideoService (reuse across cells)
        let videoService = try? AppContext.shared.service(VideoService.self)
        let controller = videoService?.playerController(for: videoID, url: videoURL)

        // Create or update player view
        if let controller = controller {
            playerView?.removeFromSuperview()
            let pv = VideoPlayerView(frame: bounds, controller: controller)
            pv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            pv.scalingMode = .aspectFill
            addSubview(pv)
            playerView = pv
        }

        // Overlay: author + description
        setupOverlay(author: data.value(forKey: "author") ?? "",
                     description: data.value(forKey: "description") ?? "")
    }

    func onSwipeIn() {
        // Start playback when this cell becomes active
        playerView?.controller.play()
    }

    func onSwipeOut() {
        // Pause when swiping away
        playerView?.controller.pause()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        playerView?.removeFromSuperview()
        playerView = nil
        overlayView?.removeFromSuperview()

        // Release player if videoID is set
        if let videoID = currentVideoID {
            let videoService = try? AppContext.shared.service(VideoService.self)
            videoService?.releasePlayer(for: videoID)
        }
        currentVideoID = nil
    }

    // MARK: - UI

    private func setupOverlay(author: String, description: String) {
        overlayView?.removeFromSuperview()

        let label = UILabel()
        label.numberOfLines = 0
        label.textColor = .white
        label.font = .systemFont(ofSize: 14)
        label.text = "@\(author)\n\(description)"
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -80),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -80),
        ])

        overlayView = label
    }
}
#endif
