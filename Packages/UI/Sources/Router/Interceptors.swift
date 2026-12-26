#if canImport(UIKit)
import UIKit

// MARK: - Auth Interceptor

/// Authentication interceptor with suspend/resume support
///
/// Demonstrates the `.suspend` pattern from the article:
/// - User not logged in + route requires auth → `.suspend`
/// - Show login UI
/// - On success, call `resume()` to continue original navigation
/// - On cancel, navigation is abandoned
///
/// Usage:
/// ```swift
/// let authInterceptor = AuthInterceptor(
///     isLoggedIn: { AuthService.shared.isLoggedIn },
///     presentLogin: { resume in
///         LoginPresenter.show { success in
///             if success { resume() }
///         }
///     }
/// )
/// router.addInterceptor(authInterceptor)
/// ```
public final class AuthInterceptor: RouterInterceptor {
    public var priority: Int { InterceptorPriority.authentication }

    private let isLoggedIn: () -> Bool
    private let presentLogin: (@escaping () -> Void) -> Void

    /// Initialize auth interceptor
    /// - Parameters:
    ///   - isLoggedIn: Closure to check login status
    ///   - presentLogin: Closure to present login UI, receives resume callback
    public init(
        isLoggedIn: @escaping () -> Bool,
        presentLogin: @escaping (@escaping () -> Void) -> Void
    ) {
        self.isLoggedIn = isLoggedIn
        self.presentLogin = presentLogin
    }

    public func intercept(navigation: RouterNavigation) -> InterceptorResult {
        // Only intercept routes that require auth
        guard navigation.requiresAuth else {
            return .proceed
        }

        // Already logged in
        if isLoggedIn() {
            return .proceed
        }

        // Not logged in - suspend and show login
        return .suspend { [weak self] resume in
            self?.presentLogin(resume)
        }
    }
}

// MARK: - Gray Release Interceptor

/// Gray release / feature flag interceptor
///
/// Demonstrates the `.redirect` pattern from the article:
/// - Native page crashes or feature disabled → `.redirect` to Web fallback
/// - Zero release needed to switch back
///
/// Usage:
/// ```swift
/// let grayInterceptor = GrayReleaseInterceptor(
///     isFeatureEnabled: { FeatureFlags.isEnabled("new_checkout") },
///     fallbackURL: "/web/checkout"
/// )
/// router.addInterceptor(grayInterceptor)
/// ```
public final class GrayReleaseInterceptor: RouterInterceptor {
    public var priority: Int { InterceptorPriority.grayRelease }

    private let pathsToCheck: Set<String>
    private let isFeatureEnabled: () -> Bool
    private let fallbackPath: String

    /// Initialize gray release interceptor
    /// - Parameters:
    ///   - pathsToCheck: Paths subject to gray release
    ///   - isFeatureEnabled: Closure to check if feature is enabled
    ///   - fallbackPath: Path to redirect to when disabled
    public init(
        pathsToCheck: Set<String>,
        isFeatureEnabled: @escaping () -> Bool,
        fallbackPath: String
    ) {
        self.pathsToCheck = pathsToCheck
        self.isFeatureEnabled = isFeatureEnabled
        self.fallbackPath = fallbackPath
    }

    public func intercept(navigation: RouterNavigation) -> InterceptorResult {
        // Only check specified paths
        guard pathsToCheck.contains(navigation.path) else {
            return .proceed
        }

        // Feature enabled - proceed normally
        if isFeatureEnabled() {
            return .proceed
        }

        // Feature disabled - redirect to fallback
        return .redirect(fallbackPath)
    }
}

// MARK: - Permission Interceptor

/// Permission/role-based access control interceptor
///
/// Usage:
/// ```swift
/// let permInterceptor = PermissionInterceptor(
///     currentUserRole: { AuthService.shared.currentUser?.role },
///     presentAccessDenied: { message in
///           alert(message)
///       }
/// )
/// router.addInterceptor(permInterceptor)
/// ```
public final class PermissionInterceptor: RouterInterceptor {
    public var priority: Int { InterceptorPriority.permission }

    private let currentUserRole: () -> String?
    private let presentAccessDenied: (String) -> Void

    public init(
        currentUserRole: @escaping () -> String?,
        presentAccessDenied: @escaping (String) -> Void
    ) {
        self.currentUserRole = currentUserRole
        self.presentAccessDenied = presentAccessDenied
    }

    public func intercept(navigation: RouterNavigation) -> InterceptorResult {
        guard let requiredRole = navigation.metadata.requiredRole else {
            return .proceed
        }

        guard let userRole = currentUserRole() else {
            presentAccessDenied("Please log in to access this feature.")
            return .reject
        }

        // Simple role hierarchy check (can be extended)
        if userRole == requiredRole || userRole == "admin" {
            return .proceed
        }

        presentAccessDenied("You don't have permission to access this feature.")
        return .reject
    }
}

// MARK: - Logging Interceptor

/// Logging interceptor for analytics/debugging
///
/// Always returns `.proceed`, just logs navigation events.
public final class LoggingInterceptor: RouterInterceptor {
    public var priority: Int { InterceptorPriority.logging }

    private let logger: (String) -> Void

    public init(logger: @escaping (String) -> Void = { print($0) }) {
        self.logger = logger
    }

    public func intercept(navigation: RouterNavigation) -> InterceptorResult {
        logger("🧭 Navigate: \(navigation.path) params=\(navigation.parameters)")
        return .proceed
    }
}

// MARK: - Priority Constants

/// Standard interceptor priorities (higher = executed first)
public enum InterceptorPriority {
    /// Authentication checks (login gate)
    public static let authentication = 100

    /// Permission/role checks
    public static let permission = 200

    /// Gray release / feature flags
    public static let grayRelease = 300

    /// A/B testing redirects
    public static let abTesting = 400

    /// Analytics and logging (lowest priority, runs last)
    public static let logging = 999
}

#endif
