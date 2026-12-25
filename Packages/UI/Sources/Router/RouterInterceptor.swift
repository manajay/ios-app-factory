#if canImport(UIKit)
import UIKit

/// Interceptor for route navigation.
///
/// Interceptors can intercept navigation requests to perform checks like:
/// - Authentication (require login)
/// - Permissions (require specific role)
/// - A/B testing (redirect based on feature flags)
///
/// Example:
/// ```swift
/// class AuthInterceptor: RouterInterceptor {
///     var priority: Int { return 100 }
///
///     func intercept(navigation: RouterNavigation) -> InterceptorResult {
///         if !AuthService.shared.isLoggedIn {
///             return .redirect("/login")
///         }
///         return .continue
///     }
/// }
/// ```
public protocol RouterInterceptor {
    /// Priority for ordering (higher = executed first)
    var priority: Int { get }

    /// Intercept a navigation request
    /// - Parameter navigation: The navigation context
    /// - Returns: Whether to continue, redirect, or block
    func intercept(navigation: RouterNavigation) -> InterceptorResult
}

/// Default priority
public extension RouterInterceptor {
    var priority: Int { return 0 }
}

/// Context passed to interceptors
public struct RouterNavigation {
    /// The target path
    public let path: String

    /// Route parameters
    public let parameters: [String: String]

    /// The source view controller (if any)
    public weak var sourceViewController: UIViewController?

    public init(path: String, parameters: [String: String] = [:], source: UIViewController? = nil) {
        self.path = path
        self.parameters = parameters
        self.sourceViewController = source
    }
}

/// Result of interceptor processing
public enum InterceptorResult {
    /// Continue to the destination
    case `continue`

    /// Redirect to a different path
    case redirect(String)

    /// Block navigation entirely
    case block

    /// Block with a callback (e.g., show login sheet, then retry)
    case blockWithCallback(() -> Void)
}

/// Extension to add interceptor support to DefaultRouter
extension DefaultRouter {
    private static var interceptorsKey: UInt8 = 0

    /// Interceptors for this router
    public var interceptors: [RouterInterceptor] {
        get {
            return objc_getAssociatedObject(self, &DefaultRouter.interceptorsKey) as? [RouterInterceptor] ?? []
        }
        set {
            objc_setAssociatedObject(self, &DefaultRouter.interceptorsKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    /// Add an interceptor
    public func addInterceptor(_ interceptor: RouterInterceptor) {
        var list = interceptors
        list.append(interceptor)
        // Sort by priority (highest first)
        interceptors = list.sorted { $0.priority > $1.priority }
    }

    /// Remove an interceptor
    public func removeInterceptor(_ interceptor: RouterInterceptor) {
        interceptors = interceptors.filter { $0.priority != interceptor.priority }
    }
}

/// Navigation handler that processes interceptors
public class InterceptorChain {
    private let interceptors: [RouterInterceptor]
    private let navigation: RouterNavigation

    public init(interceptors: [RouterInterceptor], navigation: RouterNavigation) {
        self.interceptors = interceptors
        self.navigation = navigation
    }

    /// Process the chain and return the final result
    public func process() -> InterceptorResult {
        for interceptor in interceptors {
            let result = interceptor.intercept(navigation: navigation)
            switch result {
            case .continue:
                continue
            case .redirect, .block, .blockWithCallback:
                return result
            }
        }
        return .continue
    }
}
#endif
