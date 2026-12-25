#if canImport(UIKit)
import UIKit

/// Default router implementation using UINavigationController
public class DefaultRouter: Router {
    private let registry: RouteRegistry
    private let navigationController: UINavigationController?

    public init(
        registry: RouteRegistry = RouteRegistry(),
        navigationController: UINavigationController? = nil
    ) {
        self.registry = registry
        self.navigationController = navigationController
    }

    public func register<R: Route>(_ route: R.Type) {
        registry.register(route)
    }

    public func navigate(to url: URL) -> Bool {
        // For custom scheme URLs (e.g., myapp://test/42), combine host and path
        let path: String
        if let host = url.host, !host.isEmpty {
            path = "/" + host + url.path
        } else {
            path = url.path.isEmpty ? "/" : url.path
        }

        var parameters: [String: String] = [:]

        // Extract query parameters
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let queryItems = components.queryItems {
            for item in queryItems {
                parameters[item.name] = item.value ?? ""
            }
        }

        return navigate(to: path, parameters: parameters)
    }

    public func navigate(to path: String, parameters: [String: String]) -> Bool {
        guard let (route, routeParameters) = registry.resolve(path) else {
            return false
        }

        // Merge path parameters with query parameters
        var allParameters = routeParameters
        for (key, value) in parameters {
            allParameters[key] = value
        }

        let viewController = route.makeViewController(parameters: allParameters)

        if let navigationController = navigationController {
            navigationController.pushViewController(viewController, animated: true)
        } else {
            // Fallback: try to find a navigation controller in the key window
            if let navController = findNavigationController() {
                navController.pushViewController(viewController, animated: true)
            }
        }

        return true
    }

    public func pop(animated: Bool) {
        navigationController?.popViewController(animated: animated)
    }

    public func popToRoot(animated: Bool) {
        navigationController?.popToRootViewController(animated: animated)
    }

    public func dismiss(animated: Bool, completion: (() -> Void)?) {
        navigationController?.presentedViewController?.dismiss(
            animated: animated,
            completion: completion
        )
    }

    private func findNavigationController() -> UINavigationController? {
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first else {
            return nil
        }

        return windowScene.windows.first?.rootViewController as? UINavigationController
    }
}
#endif
