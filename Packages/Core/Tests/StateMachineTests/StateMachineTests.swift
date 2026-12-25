import XCTest
import Combine
import ReactiveKit
@testable import StateMachine

final class StateMachineTests: XCTestCase {

    var bag: DisposeBag!

    override func setUp() {
        super.setUp()
        bag = DisposeBag()
    }

    override func tearDown() {
        bag.cancelAll()
        super.tearDown()
    }

    // MARK: - Initial State

    func testInitialStateIsIdle() {
        let sm = StateMachine<String, TestError>()
        XCTAssertEqual(sm.state, .idle)
        XCTAssertTrue(sm.isIdle)
        XCTAssertFalse(sm.isRunning)
        XCTAssertNil(sm.result)
        XCTAssertNil(sm.error)
    }

    // MARK: - Valid Transitions

    func testIdleToRunning() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start()
        XCTAssertTrue(sm.isRunning)
        XCTAssertEqual(sm.state, .running)
    }

    func testRunningToCompleted() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start().complete("done")
        XCTAssertEqual(sm.state, .completed("done"))
        XCTAssertEqual(sm.result, "done")
        XCTAssertFalse(sm.isRunning)
    }

    func testRunningToFailed() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start().fail(.generic)
        XCTAssertEqual(sm.state, .failed(.generic))
        XCTAssertEqual(sm.error, .generic)
    }

    func testCompletedToIdleViaReset() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start().complete("done")
        try sm.reset()
        XCTAssertTrue(sm.isIdle)
        XCTAssertNil(sm.result)
    }

    func testFailedToIdleViaReset() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start().fail(.generic)
        try sm.reset()
        XCTAssertTrue(sm.isIdle)
        XCTAssertNil(sm.error)
    }

    // MARK: - Invalid Transitions

    func testIdleToCompletedThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertThrowsError(try sm.complete("oops")) { error in
            XCTAssertEqual(error as? StateMachineError, .invalidTransition(from: "idle", to: "completed(\"oops\")"))
        }
    }

    func testIdleToFailedThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertThrowsError(try sm.fail(.generic))
    }

    func testRunningToRunningThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start())
        XCTAssertThrowsError(try sm.start())
    }

    func testRunningToIdleThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start())
        XCTAssertThrowsError(try sm.reset())
    }

    func testCompletedToRunningThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start().complete("done"))
        XCTAssertThrowsError(try sm.start())
    }

    func testFailedToRunningThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start().fail(.generic))
        XCTAssertThrowsError(try sm.start())
    }

    func testCompletedToCompletedThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start().complete("first"))
        XCTAssertThrowsError(try sm.complete("second"))
    }

    func testFailedToFailedThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start().fail(.generic))
        XCTAssertThrowsError(try sm.fail(.generic))
    }

    // MARK: - Retry

    func testRetryFromFailed() throws {
        let sm = StateMachine<String, TestError>()
        try sm.start().fail(.generic)
        try sm.retry()
        XCTAssertTrue(sm.isRunning)
    }

    func testRetryFromIdleThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertThrowsError(try sm.retry())
    }

    func testRetryFromRunningThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start())
        XCTAssertThrowsError(try sm.retry())
    }

    func testRetryFromCompletedThrows() {
        let sm = StateMachine<String, TestError>()
        XCTAssertNoThrow(try sm.start().complete("done"))
        XCTAssertThrowsError(try sm.retry())
    }

    // MARK: - Publisher (dedup)

    func testDistinctPublisherSkipsDuplicates() {
        let sm = StateMachine<String, TestError>()
        var states: [TaskState<String, TestError>] = []

        sm.distinctState
            .sink { states.append($0) }
            .store(in: bag)

        // CurrentValueSubject emits initial .idle immediately
        XCTAssertEqual(states.count, 1)
        XCTAssertEqual(states.first, .idle)
    }

    func testStatePublisherEmitsAllTransitions() {
        let sm = StateMachine<String, TestError>()
        var states: [TaskState<String, TestError>] = []

        sm.statePublisher
            .sink { states.append($0) }
            .store(in: bag)

        try? sm.start()
        try? sm.complete("done")

        // .idle (initial) + .running + .completed
        XCTAssertEqual(states.count, 3)
        XCTAssertEqual(states[0], .idle)
        XCTAssertEqual(states[1], .running)
        XCTAssertEqual(states[2], .completed("done"))
    }

    func testDistinctPublisherFiresOnActualChanges() {
        let sm = StateMachine<String, TestError>()
        var states: [TaskState<String, TestError>] = []

        sm.distinctState
            .sink { states.append($0) }
            .store(in: bag)

        try? sm.start()
        try? sm.complete("done")
        try? sm.reset()
        try? sm.start()
        try? sm.complete("done again")

        // idle → running → completed("done") → idle → running → completed("done again")
        XCTAssertEqual(states.count, 6)
    }

    // MARK: - Chaining

    func testChainingStartAndComplete() throws {
        let sm = StateMachine<Int, TestError>()
        try sm.start().complete(42)
        XCTAssertEqual(sm.result, 42)
    }

    // MARK: - Thread Safety

    func testConcurrentTransitions() {
        let sm = StateMachine<Int, TestError>()
        let group = DispatchGroup()
        var successCount = 0
        let lock = NSLock()

        for _ in 0..<100 {
            group.enter()
            DispatchQueue.global().async {
                let result = Result { try sm.start() }
                if case .success = result {
                    lock.lock()
                    successCount += 1
                    lock.unlock()
                }
                group.leave()
            }
        }

        group.wait()
        // Only one transition from idle → running should succeed
        XCTAssertEqual(successCount, 1)
        XCTAssertTrue(sm.isRunning)
    }
}

// MARK: - TestError

enum TestError: Error, Equatable {
    case generic
    case timeout
    case network(code: Int)
}
