import Foundation

/// Protocol for route registry (implemented by UI Router package)
/// This avoids circular dependency between Core and UI packages.
public protocol RouteRegistryProtocol: AnyObject {
    func resolve(_ path: String) -> (pattern: String, parameters: [String: String])?
    var registeredRoutes: [String] { get }
}

/// Central service locator providing type-safe access to registered services.
///
/// AppContext is a lightweight wrapper around Container, inspired by Telegram iOS's
/// AccountContext. It provides:
/// - Type-safe service access
/// - Optional service resolution
/// - Module registry integration
///
/// Usage:
/// ```swift
/// // Register during app startup
/// let context = AppContext.shared
/// try context.registerModule(ChatModule())
/// try context.activateModule("chat")
///
/// // Access services from anywhere
/// let chatService = try context.service(ChatService.self)
/// ```
public final class AppContext {
    public static let shared = AppContext()

    private let container: Container
    private let moduleRegistry: ModuleRegistry
    private var _routeRegistry: RouteRegistryProtocol?

    public init(
        container: Container = .shared,
        moduleRegistry: ModuleRegistry = .shared
    ) {
        self.container = container
        self.moduleRegistry = moduleRegistry
    }

    // MARK: - Route Registry

    /// Set the route registry (called from UI layer during setup)
    public func setRouteRegistry(_ registry: RouteRegistryProtocol) {
        self._routeRegistry = registry
    }

    /// Get the route registry for navigation
    public var routeRegistry: RouteRegistryProtocol? {
        return _routeRegistry
    }

    // MARK: - Service Access

    /// Resolve a required service (throws if not registered)
    public func service<T>(_ type: T.Type) throws -> T {
        return try container.resolve(type)
    }

    /// Resolve an optional service (returns nil if not registered)
    public func optionalService<T>(_ type: T.Type) -> T? {
        return container.resolveOptional(type)
    }

    /// Register a service directly
    public func register<T>(_ type: T.Type, lifetime: ServiceLifetime = .single, factory: @escaping (Container) -> T) {
        container.register(type, lifetime: lifetime, factory: factory)
    }

    /// Register a singleton instance
    public func registerSingleton<T>(_ type: T.Type, instance: T) {
        container.register(type, instance: instance)
    }

    // MARK: - Module Management

    /// Register a feature module
    public func registerModule(_ module: FeatureModule) throws {
        try moduleRegistry.register(module)
    }

    /// Activate a module and its dependencies
    public func activateModule(_ identifier: String) throws {
        try moduleRegistry.activate(identifier)
    }

    /// Activate all registered modules
    public func activateAllModules() throws {
        try moduleRegistry.activateAll()
    }

    /// Check if a module is activated
    public func isModuleActivated(_ identifier: String) -> Bool {
        return moduleRegistry.isActivated(identifier)
    }
}
