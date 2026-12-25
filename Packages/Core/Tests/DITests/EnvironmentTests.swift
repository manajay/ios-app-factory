import XCTest
@testable import DI

final class EnvironmentTests: XCTestCase {

    // MARK: - Basic Access

    func testEmptyEnvironment() {
        let env = Environment.empty
        XCTAssertTrue(env.isEmpty)
        XCTAssertEqual(env.count, 0)
        XCTAssertNil(env[String.self])
    }

    func testSetAndGet() {
        let env = Environment()
        env.set(String.self, "Alice")
        env.set(Int.self, 42)

        XCTAssertEqual(env[String.self], "Alice")
        XCTAssertEqual(env[Int.self], 42)
        XCTAssertNil(env[Double.self])
    }

    func testSubscriptGetter() {
        let env = Environment()
        env.set(String.self, "Bob")

        let name: String? = env[String.self]
        XCTAssertEqual(name, "Bob")
    }

    func testValueForType() {
        let env = Environment()
        env.set(String.self, "Charlie")

        XCTAssertEqual(env.value(for: String.self), "Charlie")
        XCTAssertNil(env.value(for: Int.self))
    }

    // MARK: - withUpdated (Immutable Update)

    func testWithUpdatedReturnsNewInstance() {
        let env = Environment()
        env.set(String.self, "Alice")

        let modified = env.withUpdated(Int.self, 42)

        // Original unchanged
        XCTAssertNil(env[Int.self])
        XCTAssertEqual(env[String.self], "Alice")

        // Modified has both
        XCTAssertEqual(modified[Int.self], 42)
        XCTAssertEqual(modified[String.self], "Alice")

        // Different instances
        XCTAssertFalse(env === modified)
    }

    func testWithUpdatedOverridesExisting() {
        let env = Environment()
        env.set(Int.self, 10)

        let modified = env.withUpdated(Int.self, 20)

        XCTAssertEqual(env[Int.self], 10)
        XCTAssertEqual(modified[Int.self], 20)
    }

    func testChainedWithUpdated() {
        let env = Environment.empty
            .withUpdated(String.self, "Alice")
            .withUpdated(Int.self, 42)
            .withUpdated(Double.self, 3.14)

        XCTAssertEqual(env[String.self], "Alice")
        XCTAssertEqual(env[Int.self], 42)
        XCTAssertEqual(env[Double.self], 3.14)
    }

    // MARK: - Parent-Child Hierarchy

    func testChildInheritsParentValues() {
        let parent = Environment()
        parent.set(String.self, "ParentValue")

        let child = parent.withUpdated(Int.self, 99)

        // Child sees parent's string
        XCTAssertEqual(child[String.self], "ParentValue")
        // Child has its own int
        XCTAssertEqual(child[Int.self], 99)
    }

    func testChildOverrideDoesNotAffectParent() {
        let parent = Environment()
        parent.set(Int.self, 10)

        let child = parent.withUpdated(Int.self, 20)

        XCTAssertEqual(parent[Int.self], 10)
        XCTAssertEqual(child[Int.self], 20)
    }

    func testParentChangesVisibleToChild() {
        let parent = Environment()
        let child = parent.withUpdated(Int.self, 1)

        // Mutate parent after child creation
        parent.set(String.self, "Hello")

        // Child should see parent's new value through the live reference
        XCTAssertEqual(child[String.self], "Hello")
    }

    func testGrandchildInheritsThroughChain() {
        let root = Environment().set(String.self, "root")
        let child = root.withUpdated(Int.self, 1)
        let grandchild = child.withUpdated(Double.self, 3.14)

        XCTAssertEqual(grandchild[String.self], "root")
        XCTAssertEqual(grandchild[Int.self], 1)
        XCTAssertEqual(grandchild[Double.self], 3.14)
    }

    // MARK: - Remove Value

    func testRemoveValue() {
        let env = Environment()
        env.set(String.self, "Alice")
        env.set(Int.self, 42)

        env.removeValue(for: String.self)

        XCTAssertNil(env[String.self])
        XCTAssertEqual(env[Int.self], 42)
    }

    // MARK: - Contains

    func testContains() {
        let env = Environment()
        env.set(String.self, "Alice")

        XCTAssertTrue(env.contains(String.self))
        XCTAssertFalse(env.contains(Int.self))
    }

    // MARK: - Bulk Access

    func testAllValues() {
        let env = Environment()
        env.set(String.self, "Alice")
        env.set(Int.self, 42)

        let all = env.all
        XCTAssertEqual(all.count, 2)
    }

    func testAllIncludesParentValues() {
        let parent = Environment().set(String.self, "Parent")
        let child = parent.withUpdated(Int.self, 42)

        let all = child.all
        XCTAssertEqual(all.count, 2)
    }

    func testIsEmpty() {
        XCTAssertTrue(Environment.empty.isEmpty)
        XCTAssertFalse(Environment().set(String.self, "x").isEmpty)
    }

    func testCount() {
        let env = Environment()
        env.set(String.self, "Alice")
        env.set(Int.self, 42)
        XCTAssertEqual(env.count, 2)
    }

    // MARK: - Merge

    func testMerging() {
        let env1 = Environment().set(String.self, "Alice")
        let env2 = Environment().set(Int.self, 42)

        let merged = env1.merging(env2)

        XCTAssertEqual(merged[String.self], "Alice")
        XCTAssertEqual(merged[Int.self], 42)
    }

    func testMergingOverride() {
        let env1 = Environment().set(Int.self, 10)
        let env2 = Environment().set(Int.self, 20)

        let merged = env1.merging(env2)

        XCTAssertEqual(merged[Int.self], 20) // env2 wins
    }

    // MARK: - DI Container Integration

    func testInitResolvingSingleService() {
        let container = Container()
        container.register(String.self, instance: "FromDI")

        let env = Environment(resolving: String.self, from: container)

        XCTAssertEqual(env[String.self], "FromDI")
    }

    func testInitResolvingMultipleServices() {
        let container = Container()
        container.register(String.self, instance: "Alice")
        container.register(Int.self, instance: 42)

        let env = Environment(resolving: String.self, Int.self, from: container)

        XCTAssertEqual(env[String.self], "Alice")
        XCTAssertEqual(env[Int.self], 42)
    }

    func testInitResolvingThreeServices() {
        let container = Container()
        container.register(String.self, instance: "Alice")
        container.register(Int.self, instance: 42)
        container.register(Double.self, instance: 3.14)

        let env = Environment(resolving: String.self, Int.self, Double.self, from: container)

        XCTAssertEqual(env[String.self], "Alice")
        XCTAssertEqual(env[Int.self], 42)
        XCTAssertEqual(env[Double.self], 3.14)
    }

    func testInitResolvingMissingService() {
        let container = Container()
        // Don't register anything

        let env = Environment(resolving: String.self, from: container)

        XCTAssertNil(env[String.self])
    }

    // MARK: - Thread Safety

    func testConcurrentSetAndGet() {
        let env = Environment()
        let group = DispatchGroup()

        // Concurrent writes
        for i in 0..<100 {
            group.enter()
            DispatchQueue.global().async {
                env.set(Int.self, i)
                group.leave()
            }
        }

        // Concurrent reads
        for _ in 0..<100 {
            group.enter()
            DispatchQueue.global().async {
                _ = env[Int.self]
                group.leave()
            }
        }

        group.wait()
        // No crash = thread safety works
        // The final value is non-deterministic, but it should be some Int
        XCTAssertNotNil(env[Int.self])
    }

    func testConcurrentWithUpdated() {
        let env = Environment().set(String.self, "base")
        let group = DispatchGroup()
        var results: [Environment] = []
        let lock = NSLock()

        for i in 0..<50 {
            group.enter()
            DispatchQueue.global().async {
                let child = env.withUpdated(Int.self, i)
                lock.lock()
                results.append(child)
                lock.unlock()
                group.leave()
            }
        }

        group.wait()
        XCTAssertEqual(results.count, 50)
        // All children should see the parent's string
        for child in results {
            XCTAssertEqual(child[String.self], "base")
        }
    }

    // MARK: - Chaining

    func testSetChaining() {
        let env = Environment()
            .set(String.self, "Alice")
            .set(Int.self, 42)
            .set(Double.self, 3.14)

        XCTAssertEqual(env[String.self], "Alice")
        XCTAssertEqual(env[Int.self], 42)
        XCTAssertEqual(env[Double.self], 3.14)
    }
}
