import XCTest
import Combine
import ReactiveKit
@testable import StateMachine

final class RetryPolicyTests: XCTestCase {

    var bag: DisposeBag!

    override func setUp() {
        super.setUp()
        bag = DisposeBag()
    }

    override func tearDown() {
        bag.cancelAll()
        super.tearDown()
    }

    // MARK: - RetryPolicy

    func testNoRetryMaxRetries() {
        XCTAssertEqual(RetryPolicy.noRetry.maxRetries, 0)
    }

    func testNoRetryDelayAlwaysZero() {
        XCTAssertEqual(RetryPolicy.noRetry.delay(forAttempt: 0), 0)
        XCTAssertEqual(RetryPolicy.noRetry.delay(forAttempt: 5), 0)
    }

    func testExponentialMaxRetries() {
        XCTAssertEqual(RetryPolicy.exponential(maxRetries: 3).maxRetries, 3)
    }

    func testExponentialDelayGrowth() {
        let policy = RetryPolicy.exponential(baseDelay: 1.0, maxRetries: 5)
        XCTAssertEqual(policy.delay(forAttempt: 0), 1.0)
        XCTAssertEqual(policy.delay(forAttempt: 1), 2.0)
        XCTAssertEqual(policy.delay(forAttempt: 2), 4.0)
        XCTAssertEqual(policy.delay(forAttempt: 3), 8.0)
    }

    func testExponentialCustomBaseDelay() {
        let policy = RetryPolicy.exponential(baseDelay: 0.5, maxRetries: 3)
        XCTAssertEqual(policy.delay(forAttempt: 0), 0.5)
        XCTAssertEqual(policy.delay(forAttempt: 1), 1.0)
        XCTAssertEqual(policy.delay(forAttempt: 2), 2.0)
    }

    // MARK: - Progress

    func testProgressInitial() {
        let progress = Progress()
        XCTAssertEqual(progress.publisher.value, 0.0)
        XCTAssertFalse(progress.isCompleted.value)
    }

    func testProgressUpdate() {
        let progress = Progress()
        progress.update(fraction: 0.5)
        XCTAssertEqual(progress.publisher.value, 0.5)
    }

    func testProgressClampsAboveOne() {
        let progress = Progress()
        progress.update(fraction: 1.5)
        XCTAssertEqual(progress.publisher.value, 1.0)
    }

    func testProgressClampsBelowZero() {
        let progress = Progress()
        progress.update(fraction: -0.5)
        XCTAssertEqual(progress.publisher.value, 0.0)
    }

    func testProgressComplete() {
        let progress = Progress()
        progress.update(fraction: 0.5)
        progress.complete()
        XCTAssertEqual(progress.publisher.value, 1.0)
        XCTAssertTrue(progress.isCompleted.value)
    }

    func testProgressReset() {
        let progress = Progress()
        progress.complete()
        progress.reset()
        XCTAssertEqual(progress.publisher.value, 0.0)
        XCTAssertFalse(progress.isCompleted.value)
    }

    func testProgressPublisher() {
        let progress = Progress()
        var values: [Double] = []

        progress.publisher.observeNext { values.append($0) }.dispose(in: bag)

        progress.update(fraction: 0.3)
        progress.update(fraction: 0.7)
        progress.complete()

        // 0.0 (initial) + 0.3 + 0.7 + 1.0
        XCTAssertEqual(values, [0.0, 0.3, 0.7, 1.0])
    }

    // MARK: - retry() function

    func testRetrySucceedsFirstAttempt() {
        let expectation = XCTestExpectation(description: "task completes")

        let disposable = retry(
            policy: .exponential(baseDelay: 0.01, maxRetries: 3),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                completion(.success("ok"))
            },
            completion: { result in
                XCTAssertEqual(result, .success("ok"))
                expectation.fulfill()
            }
        )

        wait(for: [expectation], timeout: 1.0)
        disposable.dispose()
    }

    func testRetrySucceedsAfterFailures() {
        let expectation = XCTestExpectation(description: "task retries then succeeds")
        var callCount = 0
        var retryStates: [RetryState] = []

        let disposable = retry(
            policy: .exponential(baseDelay: 0.01, maxRetries: 3),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                callCount += 1
                if callCount < 3 {
                    completion(.failure(.generic))
                } else {
                    completion(.success("finally"))
                }
            },
            onRetry: { state in retryStates.append(state) },
            completion: { result in
                XCTAssertEqual(result, .success("finally"))
                XCTAssertEqual(callCount, 3)
                XCTAssertEqual(retryStates.count, 2)
                XCTAssertEqual(retryStates[0].attempt, 1)
                XCTAssertEqual(retryStates[0].remaining, 2)
                XCTAssertEqual(retryStates[1].attempt, 2)
                XCTAssertEqual(retryStates[1].remaining, 1)
                expectation.fulfill()
            }
        )

        wait(for: [expectation], timeout: 2.0)
        disposable.dispose()
    }

    func testRetryExhaustsAllAttempts() {
        let expectation = XCTestExpectation(description: "task fails after all retries")
        var callCount = 0

        let disposable = retry(
            policy: .exponential(baseDelay: 0.01, maxRetries: 2),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                callCount += 1
                completion(.failure(.generic))
            },
            completion: { result in
                if case .failure = result {
                    // 1 initial + 2 retries = 3 total
                    XCTAssertEqual(callCount, 3)
                    expectation.fulfill()
                }
            }
        )

        wait(for: [expectation], timeout: 2.0)
        disposable.dispose()
    }

    func testNoRetryFailsImmediately() {
        let expectation = XCTestExpectation(description: "no retry fails first try")
        var callCount = 0

        let disposable = retry(
            policy: .noRetry,
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                callCount += 1
                completion(.failure(.generic))
            },
            completion: { result in
                if case .failure = result {
                    XCTAssertEqual(callCount, 1)
                    expectation.fulfill()
                }
            }
        )

        wait(for: [expectation], timeout: 1.0)
        disposable.dispose()
    }

    // MARK: - retryWith() function

    func testRetryWithStateMachineSuccess() {
        let expectation = XCTestExpectation(description: "state machine succeeds")
        let sm = StateMachine<String, TestError>()

        let disposable = retryWith(
            machine: sm,
            policy: .exponential(baseDelay: 0.01, maxRetries: 2),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                completion(.success("done"))
            }
        )

        // state machine should be completed
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertEqual(sm.result, "done")
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1.0)
        disposable.dispose()
    }

    func testRetryWithStateMachineRetriesThenFails() {
        let expectation = XCTestExpectation(description: "state machine retries and fails")
        let sm = StateMachine<String, TestError>()
        var callCount = 0

        let disposable = retryWith(
            machine: sm,
            policy: .exponential(baseDelay: 0.01, maxRetries: 1),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                callCount += 1
                completion(.failure(.timeout))
            }
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // 1 initial + 1 retry = 2 total, then fails
            XCTAssertEqual(callCount, 2)
            XCTAssertEqual(sm.error, .timeout)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 2.0)
        disposable.dispose()
    }

    func testRetryWithStateMachineRetriesThenSucceeds() {
        let expectation = XCTestExpectation(description: "state machine retries and succeeds")
        let sm = StateMachine<String, TestError>()
        var callCount = 0
        var observedStates: [TaskState<String, TestError>] = []

        sm.distinctState
            .sink { observedStates.append($0) }
            .store(in: bag)

        let disposable = retryWith(
            machine: sm,
            policy: .exponential(baseDelay: 0.01, maxRetries: 3),
            task: { (completion: @escaping (Result<String, TestError>) -> Void) in
                callCount += 1
                if callCount < 3 {
                    completion(.failure(.generic))
                } else {
                    completion(.success("ok"))
                }
            }
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            XCTAssertEqual(callCount, 3)
            XCTAssertEqual(sm.result, "ok")
            // Should have observed: idle → running → idle → running → idle → running → completed
            // (reset before each retry puts it back to idle)
            XCTAssertTrue(observedStates.contains(.completed("ok")))
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 3.0)
        disposable.dispose()
    }
}
