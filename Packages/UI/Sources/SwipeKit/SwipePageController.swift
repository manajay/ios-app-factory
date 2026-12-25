#if canImport(UIKit)
import UIKit

/// Configuration for SwipePageController
public struct SwipeConfiguration {
    /// Number of pages to preload before and after the current page
    public var preloadCount: Int

    /// Whether to enable infinite scrolling (loops back to start)
    public var isInfinite: Bool

    /// Whether to enable pull-to-refresh
    public var isRefreshEnabled: Bool

    /// Whether to enable load-more at the end
    public var isLoadMoreEnabled: Bool

    /// Spacing between pages
    public var pageSpacing: CGFloat

    public init(
        preloadCount: Int = 2,
        isInfinite: Bool = false,
        isRefreshEnabled: Bool = true,
        isLoadMoreEnabled: Bool = true,
        pageSpacing: CGFloat = 0
    ) {
        self.preloadCount = preloadCount
        self.isInfinite = isInfinite
        self.isRefreshEnabled = isRefreshEnabled
        self.isLoadMoreEnabled = isLoadMoreEnabled
        self.pageSpacing = pageSpacing
    }

    public static let `default` = SwipeConfiguration()
}

/// Vertical swipe page controller.
///
/// SwipePageController provides a TikTok/Reels-style vertical paging interface.
/// Features:
/// - Vertical paging with UICollectionView
/// - Cell lifecycle callbacks (onSwipeIn/onSwipeOut)
/// - Preloading of adjacent pages
/// - Pull-to-refresh
/// - Load-more pagination
/// - Cell type registration for reuse
///
/// Usage:
/// ```swift
/// let controller = SwipePageController(configuration: .default)
/// controller.register(VideoCell.self, forCellType: "video")
/// controller.dataSource = self
/// controller.onRefresh = { completion in ... }
/// controller.onLoadMore = { completion in ... }
/// ```
public class SwipePageController: UIViewController {

    // MARK: - Properties

    public var configuration: SwipeConfiguration

    private var collectionView: UICollectionView!
    private var cellFactories: [String: () -> SwipeContentCell] = [:]
    private var items: [SwipeItemData] = []
    private var activeCellId: String?
    private var isLoadingMore = false

    /// Data source for providing items
    public weak var dataSource: SwipePageDataSource?

    /// Delegate for swipe events
    public weak var delegate: SwipePageDelegate?

    /// Pull-to-refresh callback
    public var onRefresh: ((_ completion: @escaping () -> Void) -> Void)?

    /// Load-more callback (when scrolling near the end)
    public var onLoadMore: ((_ completion: @escaping (Bool) -> Void) -> Void)?

    /// Called when the active page changes
    public var onActivePageChanged: ((_ index: Int, _ item: SwipeItemData) -> Void)?

    // MARK: - Lifecycle

    public init(configuration: SwipeConfiguration = .default) {
        self.configuration = configuration
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupCollectionView()
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        notifyActiveCell()
    }

    // MARK: - Setup

    private func setupCollectionView() {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = configuration.pageSpacing
        layout.minimumInteritemSpacing = 0

        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.isPagingEnabled = true
        collectionView.showsVerticalScrollIndicator = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.decelerationRate = .fast

        // Register a generic cell wrapper
        collectionView.register(SwipeCollectionViewCell.self, forCellWithReuseIdentifier: "SwipeCell")

        view.addSubview(collectionView)

        // Pull-to-refresh
        if configuration.isRefreshEnabled {
            let refreshControl = UIRefreshControl()
            refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
            collectionView.refreshControl = refreshControl
        }
    }

    // MARK: - Cell Registration

    /// Register a cell factory for a given cell type
    public func register<C: SwipeContentCell & UIView>(_ cellType: C.Type, forCellType type: String) {
        cellFactories[type] = {
            return cellType.init(frame: .zero)
        }
    }

    // MARK: - Data Management

    /// Reload all data from the data source
    public func reloadData() {
        guard let dataSource = dataSource else { return }
        items = dataSource.swipeItems(for: self)
        collectionView.reloadData()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.notifyActiveCell()
        }
    }

    /// Update items directly
    public func setItems(_ newItems: [SwipeItemData]) {
        items = newItems
        collectionView.reloadData()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.notifyActiveCell()
        }
    }

    /// Append items (for load-more)
    public func appendItems(_ newItems: [SwipeItemData]) {
        let startIndex = items.count
        items.append(contentsOf: newItems)
        let indexPaths = (startIndex..<items.count).map { IndexPath(item: $0, section: 0) }
        collectionView.insertItems(at: indexPaths)
    }

    /// Get current items count
    public var itemCount: Int { items.count }

    /// Get current active index
    public var activeIndex: Int? {
        guard let activeId = activeCellId else { return nil }
        return items.firstIndex(where: { $0.id == activeId })
    }

    /// Scroll to a specific index
    public func scrollTo(index: Int, animated: Bool = true) {
        guard index >= 0 && index < items.count else { return }
        let indexPath = IndexPath(item: index, section: 0)
        collectionView.scrollToItem(at: indexPath, at: .centeredVertically, animated: animated)
    }

    // MARK: - Active Cell Notification

    private func notifyActiveCell() {
        let visibleRect = CGRect(origin: collectionView.contentOffset, size: collectionView.bounds.size)
        let centerPoint = CGPoint(x: visibleRect.midX, y: visibleRect.midY)

        guard let indexPath = collectionView.indexPathForItem(at: centerPoint) else { return }
        guard indexPath.item < items.count else { return }

        let currentItem = items[indexPath.item]

        // Notify previous active cell to swipe out
        if let prevId = activeCellId, prevId != currentItem.id {
            if let prevCell = collectionView.visibleCells.compactMap({ ($0 as? SwipeCollectionViewCell)?.contentCell }).first(where: { _ in true }) {
                prevCell.onSwipeOut()
            }
        }

        // Notify new active cell to swipe in
        if let cell = collectionView.cellForItem(at: indexPath) as? SwipeCollectionViewCell,
           let contentCell = cell.contentCell {
            contentCell.onSwipeIn()
        }

        activeCellId = currentItem.id
        onActivePageChanged?(indexPath.item, currentItem)
        delegate?.swipePage(self, didChangeTo: indexPath.item, item: currentItem)

        // Trigger load-more if near the end
        checkLoadMore(currentIndex: indexPath.item)
    }

    private func checkLoadMore(currentIndex: Int) {
        guard configuration.isLoadMoreEnabled else { return }
        guard !isLoadingMore else { return }
        let threshold = max(items.count - configuration.preloadCount - 1, 0)

        if currentIndex >= threshold && items.count > 0 {
            isLoadingMore = true
            onLoadMore? { [weak self] hasMore in
                self?.isLoadingMore = false
                if !hasMore {
                    self?.configuration.isLoadMoreEnabled = false
                }
            }
        }
    }

    // MARK: - Refresh

    @objc private func handleRefresh() {
        onRefresh? { [weak self] in
            self?.collectionView.refreshControl?.endRefreshing()
        }
    }
}

// MARK: - UICollectionViewDataSource
extension SwipePageController: UICollectionViewDataSource {
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return items.count
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "SwipeCell", for: indexPath) as! SwipeCollectionViewCell
        let item = items[indexPath.item]

        // Get or create content cell
        if cell.contentCell == nil, let factory = cellFactories[item.cellType] {
            let contentCell = factory()
            cell.setContentCell(contentCell)
        }

        cell.contentCell?.prepareForReuse()
        cell.contentCell?.bindData(item)

        return cell
    }
}

// MARK: - UICollectionViewDelegate
extension SwipePageController: UICollectionViewDelegate {
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        notifyActiveCell()
    }

    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        notifyActiveCell()
    }
}

// MARK: - UICollectionViewDelegateFlowLayout
extension SwipePageController: UICollectionViewDelegateFlowLayout {
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return collectionView.bounds.size
    }
}
#endif
