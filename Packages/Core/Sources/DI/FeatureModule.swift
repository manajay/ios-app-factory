import Foundation

/// Protocol for route registration (implemented by UI Router package)
public protocol RouteRegistering: AnyObject {
    func registerRoute(pattern: String, handler: @escaping ([String: String]) -> Any)
}

/// Protocol for feature modules that can be registered with the app.
///
/// Each feature module encapsulates a business domain (e.g., Chat, Contacts, Feed)
/// and declares its services, routes, and dependencies.
///
/// Inspired by Telegram iOS's AccountContext pattern, but using DI Container
/// for testability and decoupling.
///
/// Example:
/// ```swift
/// final class ChatModule: FeatureModule {
///     static let identifier = "chat"
///     static let dependencies = ["core"]
///
///     func registerServices(in container: Container) {
///         container.register(ChatService.self) { _ in ChatServiceImpl() }
///     }
///
///     func registerRoutes(in registry: RouteRegistering) {
///         registry.registerRoute(pattern: "/chat") { _ in ChatListViewController() }
///         registry.registerRoute(pattern: "/chat/:id") { params in ChatDetailViewController(id: params["id"]!) }
///     }
/// }
/// ```
public protocol FeatureModule {
    /// Unique identifier for this module (e.g., "chat", "contacts", "feed")
    static var identifier: String { get }

    /// Identifiers of modules this module depends on
    static var dependencies: [String] { get }

    /// Register services into the DI container
    func registerServices(in container: Container)

    /// Register routes into the route registry
    func registerRoutes(in registry: RouteRegistering)

    /// Called when the module is first activated
    func onActivate()

    /// Called when the module is deactivated (optional)
    func onDeactivate()
}

/// Default implementations for optional methods
public extension FeatureModule {
    static var dependencies: [String] { [] }
    func onActivate() {}
    func onDeactivate() {}
}
