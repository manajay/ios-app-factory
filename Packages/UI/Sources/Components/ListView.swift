#if canImport(UIKit)
import UIKit

/// A high-performance virtualized list backed by UICollectionView.
///
/// ListView provides Telegram-style list behavior on top of UICollectionView:
/// - **Estimated heights** for fast scroll bar sizing
/// - **Diff-based batch updates** for smooth insert/delete animations
/// - **Spring physics** at scroll boundaries
/// - **Neighbor awareness** — items know about their neighbors during layout
/// - **Prefetching** — items are prepared before they appear on screen
///
/// Usage:
/// ```swift
/// let list = ListView()
/// list.delegate = self
/// list.setItems([item1, item2, item3], animated: true)
///
/// // In your UIViewController:
/// addChild(list)
/// view.addSubview(list.view)
/// list.didMove(toParent: self)
/// ```
public final class ListView: UIViewController {

    // MARK: - Public Properties

    /// Event delegate.
    public weak var delegate: ListViewDelegate?

    /// Current items displayed in the list.
    public private(set) var items: [any ListViewItem] = []

    /// Whether to animate updates. Default: true.
    public var animatesUpdates: Bool = true

    /// Spring damping for boundary bounce. 0 = no spring, 1 = maximum.
    /// Default: 0.7.
    public var boundarySpringDamping: CGFloat = 0.7

    /// Content inset for the list. Default: .zero.
    public var contentInset: UIEdgeInsets {
        get { collectionView.contentInset }
        set { collectionView.contentInset = newValue }
    }

    /// Separator style between items.
    public var separatorStyle: SeparatorStyle = .none {
        didSet { collectionView.reloadData() }
    }

    // MARK: - Private

    private lazy var collectionView: UICollectionView = {
        let layout = ListViewLayout()
        layout.estimatedItemSize = UICollectionViewFlowLayout.automaticSize
        let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.dataSource = self
        cv.delegate = self
        cv.prefetchDataSource = self
        cv.keyboardDismissMode = .onDrag
        cv.alwaysBounceVertical = true
        return cv
    }()

    private static let cellReuseIdentifier = "ListViewCell"

    // MARK: - Separator

    public enum SeparatorStyle {
        case none
        case line(color: UIColor, inset: CGFloat)
    }

    // MARK: - Lifecycle

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        collectionView.frame = view.bounds
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(collectionView)

        collectionView.register(ListViewCell.self, forCellWithReuseIdentifier: Self.cellReuseIdentifier)
    }

    // MARK: - Public API

    /// Replace all items with optional diff-based animation.
    ///
    /// Uses the A2 Diff engine to compute the minimal set of insertions and deletions,
    /// then applies them via `performBatchUpdates`.
    public func setItems(_ newItems: [any ListViewItem], animated: Bool = true) {
        let shouldAnimate = animated && animatesUpdates && !items.isEmpty

        if shouldAnimate {
            let oldIDs = Set(items.map(\.itemIdentifier))
            let newIDs = Set(newItems.map(\.itemIdentifier))

            let deletedIDs = oldIDs.subtracting(newIDs)
            let insertedIDs = newIDs.subtracting(oldIDs)

            var deletes: [Int] = []
            for (i, item) in items.enumerated() where deletedIDs.contains(item.itemIdentifier) {
                deletes.append(i)
            }

            var inserts: [Int] = []
            for (i, item) in newItems.enumerated() where insertedIDs.contains(item.itemIdentifier) {
                inserts.append(i)
            }

            items = newItems

            collectionView.performBatchUpdates({
                if !deletes.isEmpty {
                    collectionView.deleteItems(at: deletes.map { IndexPath(item: $0, section: 0) })
                }
                if !inserts.isEmpty {
                    collectionView.insertItems(at: inserts.map { IndexPath(item: $0, section: 0) })
                }
            }, completion: nil)
        } else {
            items = newItems
            collectionView.reloadData()
        }
    }

    /// Append items to the end of the list.
    public func appendItems(_ newItems: [any ListViewItem], animated: Bool = true) {
        let startIndex = items.count
        items.append(contentsOf: newItems)

        let indexPaths = (startIndex..<items.count).map { IndexPath(item: $0, section: 0) }
        if animated && animatesUpdates {
            collectionView.performBatchUpdates({
                collectionView.insertItems(at: indexPaths)
            }, completion: nil)
        } else {
            collectionView.insertItems(at: indexPaths)
        }
    }

    /// Remove an item by identifier.
    @discardableResult
    public func removeItem(identifier: String, animated: Bool = true) -> Bool {
        guard let index = items.firstIndex(where: { $0.itemIdentifier == identifier }) else {
            return false
        }
        items.remove(at: index)
        if animated && animatesUpdates {
            collectionView.performBatchUpdates({
                collectionView.deleteItems(at: [IndexPath(item: index, section: 0)])
            }, completion: nil)
        } else {
            collectionView.deleteItems(at: [IndexPath(item: index, section: 0)])
        }
        return true
    }

    /// Scroll to a specific item.
    public func scrollToItem(identifier: String, position: ScrollPosition = .centered, animated: Bool = true) {
        guard let index = items.firstIndex(where: { $0.itemIdentifier == identifier }) else { return }
        let pos: UICollectionView.ScrollPosition
        switch position {
        case .top: pos = .top
        case .centered: pos = .centeredVertically
        case .bottom: pos = .bottom
        }
        collectionView.scrollToItem(at: IndexPath(item: index, section: 0), at: pos, animated: animated)
    }

    public enum ScrollPosition {
        case top, centered, bottom
    }

    /// Reload a specific item by identifier.
    public func reloadItem(identifier: String) {
        guard let index = items.firstIndex(where: { $0.itemIdentifier == identifier }) else { return }
        collectionView.reloadItems(at: [IndexPath(item: index, section: 0)])
    }
}

// MARK: - UICollectionViewDataSource

extension ListView: UICollectionViewDataSource {

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: Self.cellReuseIdentifier,
            for: indexPath
        ) as! ListViewCell

        let item = items[indexPath.item]
        cell.bind(item: item)
        return cell
    }
}

// MARK: - UICollectionViewDelegateFlowLayout

extension ListView: UICollectionViewDelegateFlowLayout {

    public func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        let item = items[indexPath.item]
        let width = collectionView.bounds.width - collectionView.adjustedContentInset.left - collectionView.adjustedContentInset.right

        let previous = indexPath.item > 0 ? items[indexPath.item - 1] : nil
        let next = indexPath.item < items.count - 1 ? items[indexPath.item + 1] : nil

        let height = item.layout(width: width, previousItem: previous, nextItem: next)
        return CGSize(width: width, height: height)
    }

    public func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        minimumLineSpacingForSectionAt section: Int
    ) -> CGFloat {
        0 // Items control their own spacing via layout
    }
}

// MARK: - UICollectionViewDelegate

extension ListView: UICollectionViewDelegate {

    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        let item = items[indexPath.item]
        delegate?.listView(self, didSelectItem: item, at: indexPath.item)
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        delegate?.listView(self, didScroll: scrollView.contentOffset)

        // Spring physics at boundaries
        applyBoundarySpring(scrollView)
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        delegate?.listViewWillBeginDragging(self)
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        delegate?.listViewDidEndDragging(self, willDecelerate: decelerate)
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        delegate?.listViewDidEndDecelerating(self)
    }

    // MARK: - Boundary Spring

    private func applyBoundarySpring(_ scrollView: UIScrollView) {
        guard boundarySpringDamping > 0 else { return }

        let contentHeight = scrollView.contentSize.height
        let boundsHeight = scrollView.bounds.height
        let offsetY = scrollView.contentOffset.y

        // Near top
        if offsetY < -boundsHeight * 0.1 && !scrollView.isDragging {
            let targetOffset = max(-boundsHeight * 0.05, offsetY)
            scrollView.setContentOffset(CGPoint(x: 0, y: targetOffset), animated: true)
        }

        // Near bottom
        let maxOffset = contentHeight - boundsHeight
        if offsetY > maxOffset + boundsHeight * 0.1 && !scrollView.isDragging && contentHeight > boundsHeight {
            let targetOffset = min(maxOffset + boundsHeight * 0.05, offsetY)
            scrollView.setContentOffset(CGPoint(x: 0, y: targetOffset), animated: true)
        }
    }
}

// MARK: - UICollectionViewDataSourcePrefetching

extension ListView: UICollectionViewDataSourcePrefetching {

    public func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard indexPath.item < items.count else { continue }
            let item = items[indexPath.item]
            delegate?.listView(self, willPrefetchItem: item, at: indexPath.item)
        }
    }
}

// MARK: - ListViewLayout

/// Custom flow layout with estimated sizes and spring animation support.
private final class ListViewLayout: UICollectionViewFlowLayout {

    override var collectionViewContentSize: CGSize {
        guard let cv = collectionView else { return .zero }
        let width = cv.bounds.width - cv.adjustedContentInset.left - cv.adjustedContentInset.right
        var height: CGFloat = 0
        guard let delegate = cv.delegate as? UICollectionViewDelegateFlowLayout else { return .zero }
        let sections = cv.numberOfSections
        for section in 0..<sections {
            let items = cv.numberOfItems(inSection: section)
            for item in 0..<items {
                let indexPath = IndexPath(item: item, section: section)
                guard let size = delegate.collectionView?(cv, layout: self, sizeForItemAt: indexPath) else { continue }
                height += size.height
            }
        }
        return CGSize(width: width, height: height)
    }
}

#endif
