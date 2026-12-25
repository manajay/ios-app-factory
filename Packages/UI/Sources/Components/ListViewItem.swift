#if canImport(UIKit)
import UIKit

// MARK: - ListViewItem

/// A data item for display in a `ListView`.
///
/// Each item provides its own height estimation, which is critical for fast scrolling
/// through large lists. The actual height is computed lazily via `layout`.
///
/// Items are also neighbor-aware: they receive info about adjacent items, allowing
/// UI optimizations like merged borders, alternating backgrounds, or grouped corners.
public protocol ListViewItem: AnyObject {
    /// Stable identity for diff-based updates.
    var itemIdentifier: String { get }

    /// Estimated height for scroll bar sizing and prefetch.
    /// Should be fast to compute — no layout work here.
    func estimatedHeight(forWidth width: CGFloat) -> CGFloat

    /// Compute the actual height. Called when the item is about to appear.
    func layout(width: CGFloat, previousItem: ListViewItem?, nextItem: ListViewItem?) -> CGFloat

    /// Bind data to a reusable cell. Called when the cell is about to display.
    func bind(to cell: ListViewCell)
}

// MARK: - NeighborDescriptor

/// Information about an item's neighbors, passed during layout.
public struct NeighborDescriptor {
    /// The item before this one (nil if first).
    public let previous: (any ListViewItem)?
    /// The item after this one (nil if last).
    public let next: (any ListViewItem)?

    /// Whether this is the first item in the list.
    public var isFirst: Bool { previous == nil }
    /// Whether this is the last item in the list.
    public var isLast: Bool { next == nil }
}

// MARK: - ListViewCell

/// Base cell class for ListView items.
///
/// Subclass this to create custom cells. The `item` property is set during `bind`.
/// Override `prepareForReuse()` to reset state.
open class ListViewCell: UICollectionViewCell {

    /// The item currently bound to this cell.
    public private(set) var item: (any ListViewItem)?

    /// Called by ListView when binding an item. Override `didBind()` for customization.
    func bind(item: any ListViewItem) {
        self.item = item
        item.bind(to: self)
        didBind()
    }

    /// Override this to customize cell content after binding.
    open func didBind() {}

    /// Called when the cell is about to be reused. Always call super.
    open override func prepareForReuse() {
        super.prepareForReuse()
        item = nil
    }
}

// MARK: - Default Implementations

extension ListViewItem {
    /// Default: use estimatedHeight as the actual height.
    public func layout(width: CGFloat, previousItem: ListViewItem?, nextItem: ListViewItem?) -> CGFloat {
        estimatedHeight(forWidth: width)
    }
}

#endif
