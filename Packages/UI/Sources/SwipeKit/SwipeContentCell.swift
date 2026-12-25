#if canImport(UIKit)
import UIKit

/// Protocol for swipe content cells.
///
/// SwipeContentCell defines the interface for cells displayed in a SwipePageController.
/// Inspired by Telegram Android's Cells pattern.
///
/// Each cell receives lifecycle callbacks as it enters and leaves the viewport:
/// - `bindData` when data is assigned
/// - `onSwipeIn` when the cell becomes the active page
/// - `onSwipeOut` when the cell is no longer the active page
/// - `prepareForReuse` when the cell is recycled
///
/// Example:
/// ```swift
/// class VideoCell: UIView, SwipeContentCell {
///     func bindData(_ data: SwipeItemData) { /* configure UI */ }
///     func onSwipeIn() { player.play() }
///     func onSwipeOut() { player.pause() }
///     func prepareForReuse() { player.reset() }
/// }
/// ```
public protocol SwipeContentCell: AnyObject {
    /// The cell's root view
    var contentView: UIView { get }

    /// Bind data to the cell
    func bindData(_ data: SwipeItemData)

    /// Called when this cell becomes the active (centered) page
    func onSwipeIn()

    /// Called when this cell is no longer the active page
    func onSwipeOut()

    /// Called when the cell is about to be reused
    func prepareForReuse()
}

/// Default implementations
public extension SwipeContentCell {
    func onSwipeIn() {}
    func onSwipeOut() {}
    func prepareForReuse() {}
}
#endif
