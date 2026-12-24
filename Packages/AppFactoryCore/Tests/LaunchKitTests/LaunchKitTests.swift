import XCTest
@testable import LaunchKit

final class LaunchKitTests: XCTestCase {

    // MARK: - Test Helpers

    final class MockTask: LaunchTask, @unchecked Sendable {
        let id: String
        let priority: LaunchPriority
        let dependencies: [String]
        let executeBlock: () -> Void

        init(id: String, priority: LaunchPriority = .normal, dependencies: [String] = [], executeBlock: @escaping () -> Void = {}) {
            self.id = id
            self.priority = priority
            self.dependencies = dependencies
            self.executeBlock = executeBlock
        }

        func execute() async {
            executeBlock()
        }
    }

    // Global counter for ordering tests
    static var executionSequence: [String] = []
    static var sequenceLock = NSLock()

    // MARK: - Tests

    func testTaskRegistration() async {
        let manager = LaunchTaskManager()
        let task = MockTask(id: "task1")
        await manager.register(task)
        let completed = await manager.isCompleted("task1")
        XCTAssertFalse(completed)
    }

    func testTaskExecutionOrder() async {
        Self.executionSequence = []
        let manager = LaunchTaskManager()

        let task1 = MockTask(id: "high") { Self.sequenceLock.lock(); Self.executionSequence.append("high"); Self.sequenceLock.unlock() }
        let task2 = MockTask(id: "low", priority: .low) { Self.sequenceLock.lock(); Self.executionSequence.append("low"); Self.sequenceLock.unlock() }
        let task3 = MockTask(id: "normal", priority: .normal) { Self.sequenceLock.lock(); Self.executionSequence.append("normal"); Self.sequenceLock.unlock() }

        await manager.register(task2)
        await manager.register(task1)
        await manager.register(task3)
        await manager.launch()

        let order = Self.executionSequence
        XCTAssertEqual(order.first, "high")
    }

    func testDependencyResolution() async {
        Self.executionSequence = []
        let manager = LaunchTaskManager()

        let task1 = MockTask(id: "base") { Self.sequenceLock.lock(); Self.executionSequence.append("base"); Self.sequenceLock.unlock() }
        let task2 = MockTask(id: "dependent", priority: .critical, dependencies: ["base"]) { Self.sequenceLock.lock(); Self.executionSequence.append("dependent"); Self.sequenceLock.unlock() }

        await manager.register(task1)
        await manager.register(task2)
        await manager.launch()

        let order = Self.executionSequence
        XCTAssertEqual(order.first, "base")
        XCTAssertEqual(order.last, "dependent")
    }

    func testPriorityOrdering() async {
        Self.executionSequence = []
        let manager = LaunchTaskManager()

        let low = MockTask(id: "low", priority: .low) { Self.sequenceLock.lock(); Self.executionSequence.append("low"); Self.sequenceLock.unlock() }
        let critical = MockTask(id: "critical", priority: .critical) { Self.sequenceLock.lock(); Self.executionSequence.append("critical"); Self.sequenceLock.unlock() }
        let high = MockTask(id: "high", priority: .high) { Self.sequenceLock.lock(); Self.executionSequence.append("high"); Self.sequenceLock.unlock() }

        await manager.register(low)
        await manager.register(critical)
        await manager.register(high)
        await manager.launch()

        let order = Self.executionSequence
        XCTAssertEqual(order, ["critical", "high", "low"])
    }

    func testLaunchOnlyOnce() async {
        var count = 0
        let manager = LaunchTaskManager()
        let task = MockTask(id: "once") { count += 1 }
        await manager.register(task)

        await manager.launch()
        await manager.launch()

        XCTAssertEqual(count, 1)
    }

    func testAppBootstrapChaining() async {
        var count = 0
        let manager = LaunchTaskManager()
        let bootstrap = AppBootstrap(manager: manager)

        let task1 = MockTask(id: "t1") { count += 1 }
        let task2 = MockTask(id: "t2") { count += 1 }

        await bootstrap.add(task1).add(task2).launch()

        XCTAssertEqual(count, 2)
    }

    func testReset() async {
        let manager = LaunchTaskManager()
        let task = MockTask(id: "resetme")
        await manager.register(task)

        await manager.launch()
        let completedAfterLaunch = await manager.isCompleted("resetme")
        XCTAssertTrue(completedAfterLaunch)

        await manager.reset()
        let completedAfterReset = await manager.isCompleted("resetme")
        XCTAssertFalse(completedAfterReset)
    }
}
