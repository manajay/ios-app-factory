import Foundation
import Combine
import ReactiveKit

// MARK: - RetryPolicy

/// Defines how to retry a failed operation.
public enum RetryPolicy {
    /// No retry — fail immediately.
    case noRetry
    /// Exponential backoff with configurable base delay and max retries.
    case exponential(baseDelay: TimeInterval = 1.0, maxRetries: Int = 3)

    /// Delay for a given attempt (0-indexed).
    /// - exponential: baseDelay * 2^attempt (1s, 2s, 4s, ...)
    /// - noRetry: always 0
    public func delay(forAttempt attempt: Int) -> TimeInterval {
        switch self {
        case .noRetry:
            return 0
        case .exponential(let baseDelay, _):
            return baseDelay * pow(2.0, Double(attempt))
        }
    }

    /// Max retry attempts. 0 for noRetry.
    public var maxRetries: Int {
        switch self {
        case .noRetry: return 0
        case .exponential(_, let max): return max
        }
    }
}

// MARK: - RetryState

/// Observable state of a retry loop.
public struct RetryState: Equatable {
    /// Current attempt number (0-indexed).
    public let attempt: Int
    /// Remaining retries.
    public let remaining: Int
    /// Seconds until next retry (0 if not waiting).
    public let delay: TimeInterval

    public init(attempt: Int = 0, remaining: Int = 0, delay: TimeInterval = 0) {
        self.attempt = attempt
        self.remaining = remaining
        self.delay = delay
    }
}

// MARK: - Retry with Completion Handler

/// Execute a task with retry. The task receives a completion handler.
///
/// ```swift
/// let disposable = retry(
///     policy: .exponential(maxRetries: 3),
///     task: { completion in
///         api.fetch { result in completion(result) }
///     },
///     onRetry: { state in print("Retry #\(state.attempt)") },
///     completion: { result in print(result) }
/// )
/// ```
@discardableResult
public func retry<T, E>(
    policy: RetryPolicy,
    task: @escaping (@escaping (Result<T, E>) -> Void) -> Void,
    onRetry: ((RetryState) -> Void)? = nil,
    completion: @escaping (Result<T, E>) -> Void
) -> Disposable {
    let bag = DisposeBag()
    var attempts = 0
    let maxRetries = policy.maxRetries

    func execute() {
        task { result in
            switch result {
            case .success:
                completion(result)
            case .failure:
                attempts += 1
                if attempts <= maxRetries {
                    let delay = policy.delay(forAttempt: attempts - 1)
                    onRetry?(RetryState(
                        attempt: attempts,
                        remaining: maxRetries - attempts,
                        delay: delay
                    ))
                    DispatchQueue.global().asyncAfter(deadline: .now() + delay) {
                        execute()
                    }.store(in: bag) // retain the work item via AnyCancellable
                } else {
                    completion(result)
                }
            }
        }
    }

    execute()
    return AnonymousDisposable { bag.cancelAll() }
}

// MARK: - Retry with StateMachine

/// Execute a task with retry, driving a StateMachine through its states.
///
/// ```swift
/// let machine = StateMachine<Data, APIError>()
/// machine.distinctState.sink { state in
///     // UI updates automatically
/// }.store(in: bag)
///
/// retryWith(
///     machine: machine,
///     policy: .exponential(maxRetries: 3),
///     task: { completion in
///         api.fetch { completion($0) }
///     }
/// )
/// ```
@discardableResult
public func retryWith<T, E>(
    machine: StateMachine<T, E>,
    policy: RetryPolicy,
    task: @escaping (@escaping (Result<T, E>) -> Void) -> Void,
    onRetry: ((RetryState) -> Void)? = nil
) -> Disposable {
    // Wrap the task to drive the state machine
    let wrappedTask: (@escaping (Result<T, E>) -> Void) -> Void = { completion in
        do { try machine.start() } catch { return }
        task { result in
            switch result {
            case .success(let value): _ = try? machine.complete(value)
            case .failure(let error): _ = try? machine.fail(error)
            }
            completion(result)
        }
    }

    // Reset before each retry attempt
    let wrappedOnRetry: ((RetryState) -> Void)? = { state in
        _ = try? machine.reset()
        onRetry?(state)
    }

    return retry(
        policy: policy,
        task: wrappedTask,
        onRetry: wrappedOnRetry,
        completion: { _ in }
    )
}

// MARK: - Progress

/// Tracks upload/download progress with Combine integration.
///
/// ```swift
/// let progress = Progress()
/// progress.publisher.sink { print("\($0 * 100)%") }.store(in: bag)
///
/// // During upload:
/// progress.update(fraction: 0.5)
/// progress.complete()
/// ```
public final class Progress {
    /// Current progress (0.0 to 1.0).
    public let publisher: Observable<Double>

    /// Whether the operation has completed.
    public let isCompleted: Observable<Bool>

    public init() {
        self.publisher = Observable(0.0)
        self.isCompleted = Observable(false)
    }

    /// Update progress. Value is clamped to [0.0, 1.0].
    public func update(fraction: Double) {
        publisher.value = min(max(fraction, 0.0), 1.0)
    }

    /// Mark as complete (sets to 1.0).
    public func complete() {
        publisher.value = 1.0
        isCompleted.value = true
    }

    /// Reset to zero.
    public func reset() {
        publisher.value = 0.0
        isCompleted.value = false
    }
}

// MARK: - AnyCancellable + DispatchQueueWork

private extension DispatchQueue {
    /// Wraps asyncAfter as an AnyCancellable for DisposeBag storage.
    func asyncAfter(deadline: DispatchTime, execute: @escaping () -> Void) -> AnyCancellable {
        let workItem = DispatchWorkItem(block: execute)
        self.asyncAfter(deadline: deadline, execute: workItem)
        return AnyCancellable { workItem.cancel() }
    }
}
