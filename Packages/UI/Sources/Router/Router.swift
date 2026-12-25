#if canImport(UIKit)
import UIKit
import DI

/// Router protocol for navigation operations
public protocol Router {
    /// Register a route
    func register<R: Route>(_ route: R.Type)

    /// Navigate to a URL path
    /// - Parameter url: URL to navigate to
    /// - Returns: true if route was matched and handled
    func navigate(to url: URL) -> Bool

    /// Navigate to a URL path with explicit parameters
    /// - Parameters:
    ///   - path: URL path to navigate to
    ///   - parameters: Additional parameters
    /// - Returns: true if route was matched and handled
    func navigate(to path: String, parameters: [String: String]) -> Bool

    /// Pop the current view controller
    func pop(animated: Bool)

    /// Pop to the root view controller
    func popToRoot(animated: Bool)

    /// Dismiss the current presented view controller
    func dismiss(animated: Bool, completion: (() -> Void)?)
}

/// Route registration and resolution
public class RouteRegistry: RouteRegistryProtocol, RouteRegistering {
    private var routes: [String] = []
    private var routeTypes: [String: Route.Type] = [:]
    private var handlerRoutes: [String: ([String: String]) -> Any] = [:]

    public init() {}

    /// Register a route
    public func register<R: Route>(_ route: R.Type) {
        let pattern = R.pattern
        guard !routes.contains(pattern) else { return }
        routes.append(pattern)
        routeTypes[pattern] = route
    }

    /// Register a route with a handler (for Core package integration)
    public func registerRoute(pattern: String, handler: @escaping ([String: String]) -> Any) {
        guard !routes.contains(pattern) else { return }
        routes.append(pattern)
        handlerRoutes[pattern] = handler
    }

    /// Resolve a URL path to a route
    /// - Parameter path: URL path to resolve
    /// - Returns: Tuple of (Route.Type, parameters) if matched
    public func resolve(_ path: String) -> (route: Route.Type, parameters: [String: String])? {
        for pattern in routes {
            let routePattern = RoutePattern(pattern)
            if let parameters = routePattern.match(path) {
                if let routeType = routeTypes[pattern] {
                    return (routeType, parameters)
                }
            }
        }
        return nil
    }

    /// Resolve a URL path (protocol conformance)
    public func resolve(_ path: String) -> (pattern: String, parameters: [String: String])? {
        for pattern in routes {
            let routePattern = RoutePattern(pattern)
            if let parameters = routePattern.match(path) {
                return (pattern, parameters)
            }
        }
        return nil
    }

    /// Get all registered routes
    public var registeredRoutes: [String] {
        return routes
    }
}
#endif
