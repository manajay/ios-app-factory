import XCTest
@testable import Router

#if canImport(UIKit)
import UIKit

final class RouterInterceptorTests: XCTestCase {

    // MARK: - InterceptorResult Tests

    func testInterceptorResultProceed() {
        let result = InterceptorResult.proceed
        if case .proceed = result {
            // Success
        } else {
            XCTFail("Expected .proceed")
        }
    }

    func testInterceptorResultRedirect() {
        let result = InterceptorResult.redirect("/fallback")
        if case .redirect(let path) = result {
            XCTAssertEqual(path, "/fallback")
        } else {
            XCTFail("Expected .redirect")
        }
    }

    func testInterceptorResultSuspend() {
        var resumeCalled = false
        let result = InterceptorResult.suspend { resume in
            resumeCalled = true
            resume()
        }

        if case .suspend(let handler) = result {
            handler()
            XCTAssertTrue(resumeCalled)
        } else {
            XCTFail("Expected .suspend")
        }
    }

    func testInterceptorResultReject() {
        let result = InterceptorResult.reject
        if case .reject = result {
            // Success
        } else {
            XCTFail("Expected .reject")
        }
    }

    // MARK: - Backward Compatibility Tests

    func testBackwardCompatibilityContinue() {
        let result: InterceptorResult = .continue
        if case .proceed = result {
            // Success - .continue maps to .proceed
        } else {
            XCTFail("Expected .continue to map to .proceed")
        }
    }

    func testBackwardCompatibilityBlock() {
        let result: InterceptorResult = .block
        if case .reject = result {
            // Success - .block maps to .reject
        } else {
            XCTFail("Expected .block to map to .reject")
        }
    }

    // MARK: - RouteMetadata Tests

    func testRouteMetadataDefault() {
        let metadata = RouteMetadata()
        XCTAssertFalse(metadata.requiresAuth)
        XCTAssertNil(metadata.requiredRole)
        XCTAssertNil(metadata.featureFlag)
        XCTAssertTrue(metadata.custom.isEmpty)
    }

    func testRouteMetadataCustom() {
        let metadata = RouteMetadata(
            requiresAuth: true,
            requiredRole: "admin",
            featureFlag: "new_checkout"
        )
        XCTAssertTrue(metadata.requiresAuth)
        XCTAssertEqual(metadata.requiredRole, "admin")
        XCTAssertEqual(metadata.featureFlag, "new_checkout")
    }

    func testRouterNavigationRequiresAuth() {
        var navigation = RouterNavigation(path: "/profile")
        XCTAssertFalse(navigation.requiresAuth)

        navigation.requiresAuth = true
        XCTAssertTrue(navigation.requiresAuth)
        XCTAssertTrue(navigation.metadata.requiresAuth)
    }

    // MARK: - InterceptorChain Tests

    func testInterceptorChainAllProceed() {
        let interceptor1 = MockInterceptor(result: .proceed, priority: 100)
        let interceptor2 = MockInterceptor(result: .proceed, priority: 50)

        let navigation = RouterNavigation(path: "/test")
        let chain = InterceptorChain(
            interceptors: [interceptor1, interceptor2],
            navigation: navigation
        )

        let result = chain.process()
        if case .proceed = result {
            // Success
        } else {
            XCTFail("Expected .proceed")
        }

        XCTAssertEqual(interceptor1.interceptCount, 1)
        XCTAssertEqual(interceptor2.interceptCount, 1)
    }

    func testInterceptorChainFirstRedirect() {
        let interceptor1 = MockInterceptor(result: .redirect("/fallback"), priority: 100)
        let interceptor2 = MockInterceptor(result: .proceed, priority: 50)

        let navigation = RouterNavigation(path: "/test")
        let chain = InterceptorChain(
            interceptors: [interceptor1, interceptor2],
            navigation: navigation
        )

        let result = chain.process()
        if case .redirect(let path) = result {
            XCTAssertEqual(path, "/fallback")
        } else {
            XCTFail("Expected .redirect")
        }

        // Second interceptor should not be called
        XCTAssertEqual(interceptor1.interceptCount, 1)
        XCTAssertEqual(interceptor2.interceptCount, 0)
    }

    func testInterceptorChainReject() {
        let interceptor1 = MockInterceptor(result: .proceed, priority: 100)
        let interceptor2 = MockInterceptor(result: .reject, priority: 50)

        let navigation = RouterNavigation(path: "/test")
        let chain = InterceptorChain(
            interceptors: [interceptor1, interceptor2],
            navigation: navigation
        )

        let result = chain.process()
        if case .reject = result {
            // Success
        } else {
            XCTFail("Expected .reject")
        }
    }

    func testInterceptorChainSuspend() {
        var resumeCalled = false
        let interceptor = MockInterceptor(
            result: .suspend { resume in
                resumeCalled = true
                resume()
            },
            priority: 100
        )

        let navigation = RouterNavigation(path: "/test")
        let chain = InterceptorChain(
            interceptors: [interceptor],
            navigation: navigation
        )

        let result = chain.process()
        if case .suspend(let handler) = result {
            handler()
            XCTAssertTrue(resumeCalled)
        } else {
            XCTFail("Expected .suspend")
        }
    }

    // MARK: - AuthInterceptor Tests

    func testAuthInterceptorLoggedIn() {
        let interceptor = AuthInterceptor(
            isLoggedIn: { true },
            presentLogin: { _ in }
        )

        var navigation = RouterNavigation(path: "/profile")
        navigation.requiresAuth = true

        let result = interceptor.intercept(navigation: navigation)
        if case .proceed = result {
            // Success - logged in, proceed
        } else {
            XCTFail("Expected .proceed when logged in")
        }
    }

    func testAuthInterceptorNotLoggedIn() {
        var loginPresented = false
        let interceptor = AuthInterceptor(
            isLoggedIn: { false },
            presentLogin: { resume in
                loginPresented = true
                // Simulate successful login
                resume()
            }
        )

        var navigation = RouterNavigation(path: "/profile")
        navigation.requiresAuth = true

        let result = interceptor.intercept(navigation: navigation)
        if case .suspend(let handler) = result {
            handler()
            XCTAssertTrue(loginPresented)
        } else {
            XCTFail("Expected .suspend when not logged in")
        }
    }

    func testAuthInterceptorNoAuthRequired() {
        let interceptor = AuthInterceptor(
            isLoggedIn: { false },
            presentLogin: { _ in }
        )

        let navigation = RouterNavigation(path: "/home")
        // requiresAuth is false by default

        let result = interceptor.intercept(navigation: navigation)
        if case .proceed = result {
            // Success - no auth required, proceed
        } else {
            XCTFail("Expected .proceed when auth not required")
        }
    }

    // MARK: - GrayReleaseInterceptor Tests

    func testGrayReleaseFeatureEnabled() {
        let interceptor = GrayReleaseInterceptor(
            pathsToCheck: ["/checkout"],
            isFeatureEnabled: { true },
            fallbackPath: "/web/checkout"
        )

        let navigation = RouterNavigation(path: "/checkout")
        let result = interceptor.intercept(navigation: navigation)

        if case .proceed = result {
            // Success - feature enabled
        } else {
            XCTFail("Expected .proceed when feature enabled")
        }
    }

    func testGrayReleaseFeatureDisabled() {
        let interceptor = GrayReleaseInterceptor(
            pathsToCheck: ["/checkout"],
            isFeatureEnabled: { false },
            fallbackPath: "/web/checkout"
        )

        let navigation = RouterNavigation(path: "/checkout")
        let result = interceptor.intercept(navigation: navigation)

        if case .redirect(let path) = result {
            XCTAssertEqual(path, "/web/checkout")
        } else {
            XCTFail("Expected .redirect when feature disabled")
        }
    }

    func testGrayReleasePathNotChecked() {
        let interceptor = GrayReleaseInterceptor(
            pathsToCheck: ["/checkout"],
            isFeatureEnabled: { false },
            fallbackPath: "/web/checkout"
        )

        let navigation = RouterNavigation(path: "/profile")
        let result = interceptor.intercept(navigation: navigation)

        if case .proceed = result {
            // Success - path not in check list
        } else {
            XCTFail("Expected .proceed for unchecked path")
        }
    }

    // MARK: - Priority Tests

    func testInterceptorPriorityOrder() {
        XCTAssertEqual(InterceptorPriority.authentication, 100)
        XCTAssertEqual(InterceptorPriority.permission, 200)
        XCTAssertEqual(InterceptorPriority.grayRelease, 300)
        XCTAssertEqual(InterceptorPriority.logging, 999)
    }
}

// MARK: - Mock Interceptor

private final class MockInterceptor: RouterInterceptor {
    let result: InterceptorResult
    let priority: Int
    var interceptCount = 0

    init(result: InterceptorResult, priority: Int) {
        self.result = result
        self.priority = priority
    }

    func intercept(navigation: RouterNavigation) -> InterceptorResult {
        interceptCount += 1
        return result
    }
}

#endif
