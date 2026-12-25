#if canImport(UIKit)
import UIKit

/// Data source for SwipePageController.
///
/// Provides the list of items to display in the swipe controller.
public protocol SwipePageDataSource: AnyObject {
    /// Return the items to display
    func swipeItems(for controller: SwipePageController) -> [SwipeItemData]
}

/// Delegate for SwipePageController events.
public protocol SwipePageDelegate: AnyObject {
    /// Called when the active page changes
    func swipePage(_ controller: SwipePageController, didChangeTo index: Int, item: SwipeItemData)

    /// Called when the user swipes to the next page
    func swipePage(_ controller: SwipePageController, willSwipeTo index: Int)

    /// Called when the user double-taps a page
    func swipePage(_ controller: SwipePageController, didTapAt index: Int)
}

/// Default implementations for optional delegate methods
public extension SwipePageDelegate {
    func swipePage(_ controller: SwipePageController, willSwipeTo index: Int) {}
    func swipePage(_ controller: SwipePageController, didTapAt index: Int) {}
}
#endif
