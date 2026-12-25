import Foundation
import Combine
import ReactiveKit

// MARK: - State

/// Represents the lifecycle of an async task.
///
/// State transitions:
/// ```
/// idle → running → completed(T) / failed(E)
/// completed/failed → idle (via reset)
/// ```
///
/// Illegal transitions (e.g. idle → completed) throw `StateMachineError`.
public enum TaskState<T, E>: Equatable where T: Equatable, E: Equatable {
    case idle
    case running
    case completed(T)
    case failed(E)
}

// MARK: - StateMachineError

/// Errors from invalid state transitions.
public enum StateMachineError: Error, Equatable {
    /// The transition is not allowed from the current state.
    case invalidTransition(from: String, to: String)
}

// MARK: - StateMachine

/// Thread-safe state machine that drives UI updates via Combine.
///
/// Usage:
/// ```swift
/// let machine = StateMachine<String, Error>()
///
/// // Observe (with dedup — only fires on actual changes)
/// machine.distinctState
///     .sink { print($0) }
///     .store(in: bag)
///
/// // Transitions
/// try machine.start()   // idle → running
/// try machine.complete("done")  // running → completed("done")
/// ```
public final class StateMachine<T, E>: @unchecked Sendable
    where T: Equatable, E: Equatable {

    private let lock = NSLock()
    private let subject: CurrentValueSubject<TaskState<T, E>, Never>

    /// Current state (read-only from outside).
    public var state: TaskState<T, E> { subject.value }

    /// Raw state publisher — emits on every `transition(to:)` call.
    public var statePublisher: AnyPublisher<TaskState<T, E>, Never> {
        subject.eraseToAnyPublisher()
    }

    /// Distinct state publisher — only fires when state actually changes.
    /// Use this for UI binding to avoid redundant updates.
    public var distinctState: AnyPublisher<TaskState<T, E>, Never> {
        subject.removeDuplicates().eraseToAnyPublisher()
    }

    /// Whether currently idle.
    public var isIdle: Bool {
        if case .idle = state { return true }
        return false
    }

    /// Whether currently running.
    public var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    /// The completed value, if any.
    public var result: T? {
        if case .completed(let value) = state { return value }
        return nil
    }

    /// The error value, if any.
    public var error: E? {
        if case .failed(let error) = state { return error }
        return nil
    }

    public init() {
        self.subject = CurrentValueSubject(.idle)
    }

    // MARK: - Transitions

    /// Start the task. idle → running.
    @discardableResult
    public func start() throws -> Self {
        try transition(to: .running)
        return self
    }

    /// Complete with a value. running → completed.
    @discardableResult
    public func complete(_ value: T) throws -> Self {
        try transition(to: .completed(value))
        return self
    }

    /// Fail with an error. running → failed.
    @discardableResult
    public func fail(_ error: E) throws -> Self {
        try transition(to: .failed(error))
        return self
    }

    /// Reset to idle. Only from completed or failed (terminal states).
    @discardableResult
    public func reset() throws -> Self {
        lock.lock()
        let current = subject.value
        lock.unlock()

        switch current {
        case .completed, .failed:
            try transition(to: .idle)
            return self
        default:
            throw StateMachineError.invalidTransition(
                from: String(describing: current), to: "idle")
        }
    }

    /// Retry: reset then start. Only from failed state.
    @discardableResult
    public func retry() throws -> Self {
        lock.lock()
        let current = subject.value
        lock.unlock()

        guard case .failed = current else {
            throw StateMachineError.invalidTransition(
                from: String(describing: current), to: "running (retry)")
        }
        try reset()
        try start()
        return self
    }

    // MARK: - Internal

    private func transition(to newState: TaskState<T, E>) throws {
        lock.lock()
        let current = subject.value
        guard isAllowed(from: current, to: newState) else {
            lock.unlock()
            throw StateMachineError.invalidTransition(
                from: String(describing: current),
                to: String(describing: newState))
        }
        subject.send(newState)
        lock.unlock()
    }

    private func isAllowed(
        from: TaskState<T, E>, to: TaskState<T, E>
    ) -> Bool {
        switch (from, to) {
        case (.idle, .running): return true
        case (.running, .completed): return true
        case (.running, .failed): return true
        case (.completed, .idle): return true
        case (.failed, .idle): return true
        default: return false
        }
    }
}
