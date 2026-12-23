import XCTest
@testable import AOPKit

#if canImport(ObjectiveC)
import ObjectiveC

// MARK: - Test Helpers

private class TestAspect: Aspect {
    var beforeCalled = false
    var afterCalled = false

    func before(_ target: AnyObject, selector: Selector, arguments: [Any]?) {
        beforeCalled = true
    }

    func after(_ target: AnyObject, selector: Selector, result: Any?) {
        afterCalled = true
    }
}

private class MinimalAspect: Aspect {}

@objc private class SwizzleTarget: NSObject {
    @objc dynamic var lastCall: String = ""

    @objc dynamic func originalMethod() {
        lastCall = "original"
    }

    @objc dynamic func swizzledMethod() {
        lastCall = "swizzled"
    }
}

// MARK: - Tests

final class AOPKitTests: XCTestCase {

    func testMethodSwizzle() {
        let target = SwizzleTarget()
        target.originalMethod()
        XCTAssertEqual(target.lastCall, "original")

        MethodSwizzler.swizzle(
            SwizzleTarget.self,
            original: #selector(SwizzleTarget.originalMethod),
            swizzled: #selector(SwizzleTarget.swizzledMethod)
        )

        target.originalMethod()
        XCTAssertEqual(target.lastCall, "swizzled")
    }

    func testAspectRegisterAndRetrieve() {
        let manager = AspectManager()
        let aspect = TestAspect()

        manager.register(aspect: aspect, for: NSObject.self, selector: #selector(NSObject.hash))

        let retrieved = manager.aspects(for: NSObject.self, selector: #selector(NSObject.hash))
        XCTAssertEqual(retrieved.count, 1)
        XCTAssertTrue(retrieved[0] === aspect)
    }

    func testAspectUnregister() {
        let manager = AspectManager()
        let aspect = TestAspect()

        manager.register(aspect: aspect, for: NSObject.self, selector: #selector(NSObject.hash))
        manager.unregister(aspect: aspect)

        let retrieved = manager.aspects(for: NSObject.self, selector: #selector(NSObject.hash))
        XCTAssertTrue(retrieved.isEmpty)
    }

    func testAspectDefaultImplementations() {
        let aspect = MinimalAspect()
        // Should not crash - default implementations are no-ops
        aspect.before(NSObject(), selector: #selector(NSObject.hash), arguments: nil)
        aspect.after(NSObject(), selector: #selector(NSObject.hash), result: nil)
    }

    func testMultipleAspectsForSameSelector() {
        let manager = AspectManager()
        let aspect1 = TestAspect()
        let aspect2 = TestAspect()

        manager.register(aspect: aspect1, for: NSObject.self, selector: #selector(NSObject.description))
        manager.register(aspect: aspect2, for: NSObject.self, selector: #selector(NSObject.description))

        let retrieved = manager.aspects(for: NSObject.self, selector: #selector(NSObject.description))
        XCTAssertEqual(retrieved.count, 2)
    }
}

#endif
