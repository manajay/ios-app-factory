#if canImport(UIKit)
import UIKit
import SwipeKit
import DI

/// Feed screen — TikTok-style vertical video feed.
///
/// Demonstrates:
/// - SwipePageController for vertical paging
/// - SwipeContentCell registration for cell type reuse
/// - Pull-to-refresh and load-more pagination
/// - Preloading strategy via VideoService
final class FeedViewController: UIViewController {

    // MARK: - Properties

    private let viewModel: FeedViewModel
    private let swipeController = SwipePageController(configuration: {
        var config = SwipeConfiguration.default
        config.preloadCount = 2
        config.isRefreshEnabled = true
        config.isLoadMoreEnabled = true
        return config
    }())

    // MARK: - Init

    init() {
        guard let videoService = try? AppContext.shared.service(VideoService.self) else {
            fatalError("VideoService not registered")
        }
        self.viewModel = FeedViewModel(videoService: videoService)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupSwipeController()
        setupCallbacks()
        viewModel.loadFeed()
    }

    // MARK: - Setup

    private func setupSwipeController() {
        addChild(swipeController)
        view.addSubview(swipeController.view)
        swipeController.view.frame = view.bounds
        swipeController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        swipeController.didMove(toParent: self)

        // Register cell type for video content
        swipeController.register(FeedCell.self, forCellType: "video")
    }

    private func setupCallbacks() {
        // Pull-to-refresh
        swipeController.onRefresh = { [weak self] completion in
            self?.viewModel.loadFeed()
            // Complete after data loads
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                completion()
            }
        }

        // Load-more pagination
        swipeController.onLoadMore = { [weak self] completion in
            self?.viewModel.loadMore()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                completion(true) // hasMore = true
            }
        }

        // Active page changed — trigger preload of upcoming videos
        swipeController.onActivePageChanged = { [weak self] index, item in
            guard let self = self else { return }
            // Preload 3 videos ahead
            let preloadStart = index + 1
            let preloadEnd = min(index + 4, self.viewModel.videos.count)
            if preloadStart < preloadEnd {
                let urls = self.viewModel.videos[preloadStart..<preloadEnd].map(\.videoURL)
                let videoService = try? AppContext.shared.service(VideoService.self)
                videoService?.preload(urls: urls)
            }
        }
    }

    // MARK: - Data Update

    private func updateSwipeItems() {
        let items = viewModel.videos.map { video in
            SwipeItemData(
                id: video.id,
                cellType: "video",
                payload: [
                    "videoURL": video.videoURL.absoluteString,
                    "author": video.author,
                    "description": video.description,
                    "likeCount": "\(video.likeCount)",
                ]
            )
        }
        swipeController.setItems(items)
    }
}
#endif
