#if canImport(UIKit)
import UIKit

/// Container that manages a stack of pages.
///
/// PageContainer handles:
/// - Push/pop navigation between pages
/// - Lifecycle callbacks delegation
/// - Page stack management
/// - Deep link restoration
///
/// Usage:
/// ```swift
/// let container = PageContainer(navigationController: navController)
/// container.push(ChatListPage(viewModel: chatVM))
/// container.push(ChatDetailPage(chatId: "123"))
/// container.pop()
/// ```
public final class PageContainer {
    private weak var navigationController: UINavigationController?
    private var pages: [String: AnyPage] = [:]
    private var pageStack: [String] = []
    private let lock = NSLock()

    public init(navigationController: UINavigationController? = nil) {
        self.navigationController = navigationController
    }

    /// Set the navigation controller
    public func setNavigationController(_ controller: UINavigationController) {
        self.navigationController = controller
    }

    // MARK: - Push

    /// Push a page onto the stack
    /// - Parameters:
    ///   - page: The page to push
    ///   - animated: Whether to animate the transition
    public func push<P: Page>(_ page: P, animated: Bool = true) {
        let anyPage = AnyPage(page)
        pushAny(anyPage, animated: animated)
    }

    /// Push a type-erased page
    public func pushAny(_ page: AnyPage, animated: Bool = true) {
        lock.lock()
        pages[page.pageIdentifier] = page
        pageStack.append(page.pageIdentifier)
        lock.unlock()

        if let navController = navigationController {
            navController.pushViewController(page.viewController, animated: animated)
        }

        page.onPageAppear()
    }

    // MARK: - Pop

    /// Pop the current page
    /// - Parameter animated: Whether to animate the transition
    /// - Returns: The popped page, if any
    public func pop(animated: Bool = true) -> AnyPage? {
        lock.lock()
        guard let identifier = pageStack.popLast() else {
            lock.unlock()
            return nil
        }
        let page = pages.removeValue(forKey: identifier)
        lock.unlock()

        navigationController?.popViewController(animated: animated)
        page?.onPageDisappear()
        page?.onPageDestroy()

        // Notify new top page
        if let topId = pageStack.last, let topPage = pages[topId] {
            topPage.onPageAppear()
        }

        return page
    }

    /// Pop to a specific page by identifier
    /// - Parameters:
    ///   - identifier: The page identifier to pop to
    ///   - animated: Whether to animate the transition
    /// - Returns: The number of pages popped
    public func popTo(identifier: String, animated: Bool = true) -> Int {
        lock.lock()
        guard let index = pageStack.firstIndex(of: identifier) else {
            lock.unlock()
            return 0
        }

        let poppedCount = pageStack.count - index - 1
        let poppedIds = Array(pageStack.suffix(poppedCount))
        pageStack = Array(pageStack.prefix(index + 1))

        for id in poppedIds {
            if let page = pages.removeValue(forKey: id) {
                page.onPageDisappear()
                page.onPageDestroy()
            }
        }
        lock.unlock()

        // Find the view controller to pop to
        if let navController = navigationController,
           let targetVC = navController.viewControllers.first(where: { vc in
               // Match by checking if any page's viewController matches
               false // Would need to track VC → identifier mapping
           }) {
            navController.popToViewController(targetVC, animated: animated)
        }

        return poppedCount
    }

    /// Pop to the root page
    /// - Parameter animated: Whether to animate the transition
    /// - Returns: The number of pages popped
    public func popToRoot(animated: Bool = true) -> Int {
        lock.lock()
        guard pageStack.count > 1 else {
            lock.unlock()
            return 0
        }

        let poppedCount = pageStack.count - 1
        let poppedIds = Array(pageStack.dropFirst())
        pageStack = [pageStack[0]]

        for id in poppedIds {
            if let page = pages.removeValue(forKey: id) {
                page.onPageDisappear()
                page.onPageDestroy()
            }
        }
        lock.unlock()

        navigationController?.popToRootViewController(animated: animated)

        // Notify root page
        if let rootId = pageStack.first, let rootPage = pages[rootId] {
            rootPage.onPageAppear()
        }

        return poppedCount
    }

    // MARK: - Replace

    /// Replace the current page with a new one
    /// - Parameters:
    ///   - page: The new page
    ///   - animated: Whether to animate the transition
    public func replace<P: Page>(with page: P, animated: Bool = true) {
        _ = pop(animated: false)
        push(page, animated: animated)
    }

    /// Replace all pages with a new root page
    /// - Parameters:
    ///   - page: The new root page
    ///   - animated: Whether to animate the transition
    public func setRoot<P: Page>(_ page: P, animated: Bool = true) {
        lock.lock()
        // Destroy all existing pages
        for id in pageStack {
            if let existingPage = pages.removeValue(forKey: id) {
                existingPage.onPageDisappear()
                existingPage.onPageDestroy()
            }
        }
        pageStack = []
        lock.unlock()

        let anyPage = AnyPage(page)
        lock.lock()
        pages[anyPage.pageIdentifier] = anyPage
        pageStack = [anyPage.pageIdentifier]
        lock.unlock()

        navigationController?.setViewControllers([anyPage.viewController], animated: animated)
        anyPage.onPageAppear()
    }

    // MARK: - Query

    /// Get the current top page
    public var topPage: AnyPage? {
        lock.lock()
        defer { lock.unlock() }
        guard let id = pageStack.last else { return nil }
        return pages[id]
    }

    /// Get a page by identifier
    public func page(identifier: String) -> AnyPage? {
        lock.lock()
        defer { lock.unlock() }
        return pages[identifier]
    }

    /// Get all page identifiers in the stack (bottom to top)
    public var stack: [String] {
        lock.lock()
        defer { lock.unlock() }
        return pageStack
    }

    /// Number of pages in the stack
    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return pageStack.count
    }

    /// Check if a page with the given identifier exists
    public func contains(identifier: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return pages[identifier] != nil
    }

    // MARK: - Cleanup

    /// Remove all pages and clear the stack
    public func clear() {
        lock.lock()
        for id in pageStack {
            if let page = pages.removeValue(forKey: id) {
                page.onPageDisappear()
                page.onPageDestroy()
            }
        }
        pageStack = []
        lock.unlock()

        navigationController?.setViewControllers([], animated: false)
    }
}
#endif
