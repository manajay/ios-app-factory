#if canImport(UIKit)
import UIKit
import SwipeKit

/// Feed view controller using SwipePageController.
///
/// Demonstrates the SwipeKit integration for a TikTok/Reels-style feed.
final class FeedViewController: UIViewController {
    private let viewModel: FeedViewModel
    private var swipeController: SwipePageController!

    init(viewModel: FeedViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupSwipeController()
        setupBindings()
        viewModel.loadInitial()
    }

    private func setupSwipeController() {
        let config = SwipeConfiguration(
            preloadCount: 2,
            isInfinite: false,
            isRefreshEnabled: true,
            isLoadMoreEnabled: true
        )

        swipeController = SwipePageController(configuration: config)
        swipeController.view.translatesAutoresizingMaskIntoConstraints = false

        // Register feed cell type
        swipeController.register(FeedCell.self, forCellType: "feed")

        // Setup callbacks
        swipeController.dataSource = self

        swipeController.onRefresh = { [weak self] completion in
            Task {
                await self?.viewModel.refresh()
                completion()
            }
        }

        swipeController.onLoadMore = { [weak self] completion in
            self?.viewModel.loadMore()
            // Completion will be called when new items are loaded
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                completion(true) // hasMore
            }
        }

        swipeController.onActivePageChanged = { [weak self] index, item in
            self?.onActivePageChanged(index: index, item: item)
        }

        // Add as child
        addChild(swipeController)
        view.addSubview(swipeController.view)
        swipeController.didMove(toParent: self)

        NSLayoutConstraint.activate([
            swipeController.view.topAnchor.constraint(equalTo: view.topAnchor),
            swipeController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            swipeController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            swipeController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupBindings() {
        viewModel.items.observeNext { [weak self] items in
            let swipeItems = items.map { item in
                SwipeItemData(
                    id: item.id,
                    cellType: "feed",
                    payload: ["feedItem": item]
                )
            }
            self?.swipeController.setItems(swipeItems)
        }.dispose(in: bag)
    }

    private let bag = DisposeBag()

    private func onActivePageChanged(index: Int, item: SwipeItemData) {
        // Could trigger video playback, analytics, etc.
        print("Active page: \(index)")
    }
}

// MARK: - SwipePageDataSource
extension FeedViewController: SwipePageDataSource {
    func swipeItems(for controller: SwipePageController) -> [SwipeItemData] {
        return viewModel.items.value.map { item in
            SwipeItemData(
                id: item.id,
                cellType: "feed",
                payload: ["feedItem": item]
            )
        }
    }
}

// MARK: - DisposeBag (import from ReactiveKit)
// Note: DisposeBag is in Core/ReactiveKit, imported via SwipeKit dependency
import DI
#endif
