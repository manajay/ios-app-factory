import XCTest
@testable import Router

#if canImport(UIKit)
import UIKit

final class RouterTests: XCTestCase {

    // MARK: - RoutePattern Tests

    func testRoutePatternStaticMatch() {
        let pattern = RoutePattern("/settings")

        XCTAssertNotNil(pattern.match("/settings"))
        XCTAssertNil(pattern.match("/profile"))
        XCTAssertNil(pattern.match("/settings/extra"))
    }

    func testRoutePatternWithParameter() {
        let pattern = RoutePattern("/user/:id")

        let result = pattern.match("/user/123")
        XCTAssertNotNil(result)
        XCTAssertEqual(result?["id"], "123")

        XCTAssertNil(pattern.match("/user"))
        XCTAssertNil(pattern.match("/profile/123"))
    }

    func testRoutePatternMultipleParameters() {
        let pattern = RoutePattern("/user/:userId/post/:postId")

        let result = pattern.match("/user/42/post/99")
        XCTAssertNotNil(result)
        XCTAssertEqual(result?["userId"], "42")
        XCTAssertEqual(result?["postId"], "99")

        XCTAssertNil(pattern.match("/user/42/post"))
        XCTAssertNil(pattern.match("/user/42"))
    }

    // MARK: - RouteRegistry Tests

    struct TestRoute: Route {
        static let pattern = "/test/:id"

        static func makeViewController(parameters: [String: String]) -> UIViewController {
            let vc = UIViewController()
            vc.title = parameters["id"]
            return vc
        }
    }

    struct StaticRoute: Route {
        static let pattern = "/static"

        static func makeViewController(parameters: [String: String]) -> UIViewController {
            return UIViewController()
        }
    }

    func testRouteRegistryRegistration() {
        let registry = RouteRegistry()
        registry.register(TestRoute.self)
        registry.register(StaticRoute.self)

        XCTAssertEqual(registry.registeredRoutes.count, 2)
        XCTAssertTrue(registry.registeredRoutes.contains("/test/:id"))
        XCTAssertTrue(registry.registeredRoutes.contains("/static"))
    }

    func testRouteRegistryDuplicateRegistration() {
        let registry = RouteRegistry()
        registry.register(TestRoute.self)
        registry.register(TestRoute.self)

        XCTAssertEqual(registry.registeredRoutes.count, 1)
    }

    func testRouteRegistryResolution() {
        let registry = RouteRegistry()
        registry.register(TestRoute.self)
        registry.register(StaticRoute.self)

        let result1 = registry.resolve("/test/abc")
        XCTAssertNotNil(result1)
        XCTAssertEqual(result1?.parameters["id"], "abc")

        let result2 = registry.resolve("/static")
        XCTAssertNotNil(result2)
        XCTAssertTrue(result2?.parameters.isEmpty ?? false)

        let result3 = registry.resolve("/unknown")
        XCTAssertNil(result3)
    }

    // MARK: - DefaultRouter Tests

    func testRouterNavigationWithNavigationController() {
        let registry = RouteRegistry()
        registry.register(TestRoute.self)

        let navigationController = UINavigationController()
        let router = DefaultRouter(registry: registry, navigationController: navigationController)

        let result = router.navigate(to: "/test/xyz", parameters: [:])

        XCTAssertTrue(result)
        XCTAssertEqual(navigationController.viewControllers.count, 1)
        XCTAssertEqual(navigationController.topViewController?.title, "xyz")
    }

    func testRouterNavigationWithQueryParameters() {
        let registry = RouteRegistry()
        registry.register(TestRoute.self)

        let navigationController = UINavigationController()
        let router = DefaultRouter(registry: registry, navigationController: navigationController)

        let url = URL(string: "myapp://test/42?foo=bar")!
        let result = router.navigate(to: url)

        XCTAssertTrue(result)
        XCTAssertEqual(navigationController.viewControllers.count, 1)
        XCTAssertEqual(navigationController.topViewController?.title, "42")
    }

    func testRouterNavigationUnknownRoute() {
        let router = DefaultRouter()

        let result = router.navigate(to: "/unknown/route", parameters: [:])

        XCTAssertFalse(result)
    }

    func testRouterPop() {
        let navigationController = UINavigationController()
        let rootVC = UIViewController()
        navigationController.pushViewController(rootVC, animated: false)

        let router = DefaultRouter(navigationController: navigationController)

        let detailVC = UIViewController()
        navigationController.pushViewController(detailVC, animated: false)
        XCTAssertEqual(navigationController.viewControllers.count, 2)

        router.pop(animated: false)
        XCTAssertEqual(navigationController.viewControllers.count, 1)
    }

    func testRouterPopToRoot() {
        let navigationController = UINavigationController()
        let rootVC = UIViewController()
        navigationController.pushViewController(rootVC, animated: false)

        let router = DefaultRouter(navigationController: navigationController)

        navigationController.pushViewController(UIViewController(), animated: false)
        navigationController.pushViewController(UIViewController(), animated: false)
        XCTAssertEqual(navigationController.viewControllers.count, 3)

        router.popToRoot(animated: false)
        XCTAssertEqual(navigationController.viewControllers.count, 1)
    }
}
#endif
