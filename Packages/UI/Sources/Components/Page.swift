#if canImport(UIKit)
import UIKit

/// Protocol for pages in the app.
///
/// A Page represents a screen or view that can be managed by a PageContainer.
/// It follows the Controller → Page → Component pattern inspired by Telegram iOS.
///
/// The Page protocol provides:
/// - Lifecycle callbacks (appear, disappear, destroy)
/// - View controller access
/// - Unique page identifier
///
/// Example:
/// ```swift
/// class ChatListPage: Page {
///     let pageIdentifier = "chat.list"
///     private let viewModel: ChatListViewModel
///     private(set) lazy var viewController: UIViewController = ChatListViewController(page: self)
///
///     init(viewModel: ChatListViewModel) {
///         self.viewModel = viewModel
///     }
///
///     func onPageAppear() { viewModel.loadChats() }
///     func onPageDisappear() {}
///     func onPageDestroy() {}
/// }
/// ```
public protocol Page: AnyObject {
    /// Unique identifier for this page (e.g., "chat.list", "settings.profile")
    var pageIdentifier: String { get }

    /// The view controller associated with this page
    var viewController: UIViewController { get }

    /// Called when the page becomes visible
    func onPageAppear()

    /// Called when the page is no longer visible
    func onPageDisappear()

    /// Called when the page is being removed from the container
    func onPageDestroy()

    /// Called when the page receives new data/parameters
    func onUpdate(parameters: [String: String])
}

/// Default implementations for optional methods
public extension Page {
    func onPageAppear() {}
    func onPageDisappear() {}
    func onPageDestroy() {}
    func onUpdate(parameters: [String: String]) {}
}

/// Type-erased wrapper for pages
public final class AnyPage {
    public let pageIdentifier: String
    public let viewController: UIViewController

    private let _onAppear: () -> Void
    private let _onDisappear: () -> Void
    private let _onDestroy: () -> Void
    private let _onUpdate: ([String: String]) -> Void

    public init<P: Page>(_ page: P) {
        self.pageIdentifier = page.pageIdentifier
        self.viewController = page.viewController
        self._onAppear = { [weak page] in page?.onPageAppear() }
        self._onDisappear = { [weak page] in page?.onPageDisappear() }
        self._onDestroy = { [weak page] in page?.onPageDestroy() }
        self._onUpdate = { [weak page] params in page?.onUpdate(parameters: params) }
    }

    public func onPageAppear() { _onAppear() }
    public func onPageDisappear() { _onDisappear() }
    public func onPageDestroy() { _onDestroy() }
    public func onUpdate(parameters: [String: String]) { _onUpdate(parameters) }
}
#endif
