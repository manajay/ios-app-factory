#if canImport(UIKit)
import UIKit

/// A route definition with URL pattern and view controller factory
public protocol Route {
    /// URL pattern, e.g., "/user/:id"
    static var pattern: String { get }

    /// Creates the view controller for this route
    static func makeViewController(parameters: [String: String]) -> UIViewController
}

/// Pattern parser that extracts named parameters from URL paths
public struct RoutePattern {
    private let components: [String]

    public init(_ pattern: String) {
        self.components = pattern.split(separator: "/").map(String.init)
    }

    /// Matches a URL path and extracts parameters
    /// - Parameter path: URL path to match, e.g., "/user/123"
    /// - Returns: Dictionary of extracted parameters, or nil if no match
    public func match(_ path: String) -> [String: String]? {
        let pathComponents = path.split(separator: "/").map(String.init)

        guard components.count == pathComponents.count else {
            return nil
        }

        var parameters: [String: String] = [:]

        for (pattern, value) in zip(components, pathComponents) {
            if pattern.hasPrefix(":") {
                // Parameter placeholder
                let paramName = String(pattern.dropFirst())
                parameters[paramName] = value
            } else if pattern != value {
                // Static segment mismatch
                return nil
            }
        }

        return parameters
    }
}
#endif
