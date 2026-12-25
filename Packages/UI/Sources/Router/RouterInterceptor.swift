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

    /// Route metadata (e.g., requiresAuth, permissions)
    public var metadata: RouteMetadata

    public init(
        path: String,
        parameters: [String: String] = [:],
        source: UIViewController? = nil,
        metadata: RouteMetadata = RouteMetadata()
    ) {
        self.path = path
        self.parameters = parameters
        self.sourceViewController = source
        self.metadata = metadata
    }

    /// Convenience: whether this route requires authentication
    public var requiresAuth: Bool {
        get { metadata.requiresAuth }
        set { metadata.requiresAuth = newValue }
    }
}

/// Metadata for route requirements
///
/// Used by interceptors to make decisions about navigation.
///
/// Example:
/// ```swift
/// let navigation = RouterNavigation(
///     path: "/profile",
///     metadata: RouteMetadata(requiresAuth: true, requiredRole: "admin")
/// )
/// ```
public struct RouteMetadata {
    /// Whether this route requires authentication
    public var requiresAuth: Bool = false

    /// Required role/permission (if any)
    public var requiredRole: String?

    /// Feature flag key (for A/B testing interceptors)
    public var featureFlag: String?

    /// Custom attributes for extensibility
    public var custom: [String: Any] = [:]

    public init(
        requiresAuth: Bool = false,
        requiredRole: String? = nil,
        featureFlag: String? = nil,
        custom: [String: Any] = [:]
    ) {
        self.requiresAuth = requiresAuth
        self.requiredRole = requiredRole
        self.featureFlag = featureFlag
        self.custom = custom
    }
}

/// Result of interceptor processing
///
/// Four-state model for route interception:
/// - `.proceed`: Continue to destination
/// - `.redirect`: Redirect to different path (e.g., gray release fallback)
/// - `.suspend`: Pause navigation, resume later (e.g., login gate)
/// - `.reject`: Block navigation entirely
///
/// Example - Login gate with suspend:
/// ```swift
/// class AuthInterceptor: RouterInterceptor {
///     var priority: Int { 100 }
///
///     func intercept(navigation: RouterNavigation) -> InterceptorResult {
///         guard navigation.requiresAuth else { return .proceed }
///
///         if AuthService.shared.isLoggedIn {
///             return .proceed
///         } else {
///             return .suspend { resume in
///                 LoginPresenter.show { success in
///                     if success { resume() }
///                 }
///             }
///         }
///     }
/// }
/// ```
public enum InterceptorResult {
    /// Continue to the destination
    case proceed

    /// Redirect to a different path (e.g., gray release → Web fallback)
    case redirect(String)

    /// Suspend navigation with resume callback (e.g., login gate)
    /// The closure receives a `resume` function to call when ready to continue
    case suspend((@escaping () -> Void) -> Void)

    /// Reject navigation entirely
    case reject
}

// MARK: - Backward Compatibility

public extension InterceptorResult {
    /// Alias for `.proceed`
    static var `continue`: InterceptorResult { .proceed }

    /// Alias for `.reject`
    static var block: InterceptorResult { .reject }

    /// Convert old `.blockWithCallback` to `.suspend`
    static func blockWithCallback(_ callback: @escaping () -> Void) -> InterceptorResult {
        .suspend { resume in
            callback()
            // Note: old API doesn't support resume, so we call it immediately
            // New code should use .suspend directly
        }
    }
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
    ///
    /// Interceptors are executed in priority order (highest first).
    /// - `.proceed`: Continue to next interceptor
    /// - `.redirect`: Return immediately with new path
    /// - `.suspend`: Return immediately with suspend handler
    /// - `.reject`: Return immediately, block navigation
    public func process() -> InterceptorResult {
        for interceptor in interceptors {
            let result = interceptor.intercept(navigation: navigation)
            switch result {
            case .proceed:
                continue
            case .redirect, .suspend, .reject:
                return result
            }
        }
        return .proceed
    }
}
#endif
