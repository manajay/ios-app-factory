#if canImport(UIKit)
import UIKit

/// Events from a `ListView`.
public protocol ListViewDelegate: AnyObject {

    /// An item was tapped.
    func listView(_ listView: ListView, didSelectItem item: any ListViewItem, at index: Int)

    /// The list scrolled to a new offset.
    func listView(_ listView: ListView, didScroll contentOffset: CGPoint)

    /// An item is being prefetched (scrolling is approaching it).
    func listView(_ listView: ListView, willPrefetchItem item: any ListViewItem, at index: Int)

    /// User started dragging.
    func listViewWillBeginDragging(_ listView: ListView)

    /// User stopped dragging.
    func listViewDidEndDragging(_ listView: ListView, willDecelerate decelerate: Bool)

    /// Scrolling deceleration stopped.
    func listViewDidEndDecelerating(_ listView: ListView)
}

// MARK: - Default Implementations (all optional)

extension ListViewDelegate {
    public func listView(_ listView: ListView, didSelectItem item: any ListViewItem, at index: Int) {}
    public func listView(_ listView: ListView, didScroll contentOffset: CGPoint) {}
    public func listView(_ listView: ListView, willPrefetchItem item: any ListViewItem, at index: Int) {}
    public func listViewWillBeginDragging(_ listView: ListView) {}
    public func listViewDidEndDragging(_ listView: ListView, willDecelerate decelerate: Bool) {}
    public func listViewDidEndDecelerating(_ listView: ListView) {}
}

#endif
