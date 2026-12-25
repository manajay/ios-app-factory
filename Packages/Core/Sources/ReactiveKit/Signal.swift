import Foundation
import Combine

/// A one-way event stream backed by Combine's PassthroughSubject.
///
/// Unlike Observable, Signal has no current value — it only emits events
/// as they happen. Suitable for user actions, network events, etc.
///
/// Usage:
/// ```swift
/// let onTap = Signal<Void>()
///
/// onTap.publisher
///     .sink { print("tapped!") }
///     .store(in: bag)
///
/// onTap.send(())
/// ```
public final class Signal<T>: @unchecked Sendable {
    private let subject = PassthroughSubject<T, Never>()
    private var subscriptions: [AnyCancellable] = []

    public init() {}

    /// Emit a value to all subscribers.
    public func send(_ value: T) {
        subject.send(value)
    }

    /// Combine Publisher for this signal.
    public var publisher: AnyPublisher<T, Never> {
        subject.eraseToAnyPublisher()
    }

    /// Subscribe with a closure.
    @discardableResult
    public func observe(_ handler: @escaping (T) -> Void) -> Disposable {
        let cancellable = subject.sink(receiveValue: handler)
        return AnonymousDisposable { cancellable.cancel() }
    }
}

// MARK: - Signal Operators (Combine convenience)

extension Signal {
    /// Map values to a different type.
    public func map<U>(_ transform: @escaping (T) -> U) -> Signal<U> {
        let result = Signal<U>()
        let cancellable = publisher
            .map(transform)
            .sink { result.send($0) }
        result.subscriptions.append(cancellable)
        return result
    }

    /// Filter values by a predicate.
    public func filter(_ predicate: @escaping (T) -> Bool) -> Signal<T> {
        let result = Signal<T>()
        let cancellable = publisher
            .filter(predicate)
            .sink { result.send($0) }
        result.subscriptions.append(cancellable)
        return result
    }

    /// Only emit distinct consecutive values (requires Equatable).
    public func distinctUntilChanged() -> Signal<T> where T: Equatable {
        let result = Signal<T>()
        let cancellable = publisher
            .removeDuplicates()
            .sink { result.send($0) }
        result.subscriptions.append(cancellable)
        return result
    }

    /// Throttle: emit at most one value per interval.
    public func throttle(for interval: DispatchQueue.SchedulerTimeType.Stride, scheduler: DispatchQueue, latest: Bool) -> Signal<T> {
        let result = Signal<T>()
        let cancellable = publisher
            .throttle(for: interval, scheduler: scheduler, latest: latest)
            .sink { result.send($0) }
        result.subscriptions.append(cancellable)
        return result
    }

    /// Debounce: wait for silence before emitting.
    public func debounce(for interval: DispatchQueue.SchedulerTimeType.Stride, scheduler: DispatchQueue) -> Signal<T> {
        let result = Signal<T>()
        let cancellable = publisher
            .debounce(for: interval, scheduler: scheduler)
            .sink { result.send($0) }
        result.subscriptions.append(cancellable)
        return result
    }
}
