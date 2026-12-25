import Foundation
import Combine

/// A thread-safe observable value with Combine Publisher support.
///
/// Usage:
/// ```swift
/// let name = Observable("Alice")
///
/// // Combine style
/// name.publisher
///     .receive(on: DispatchQueue.main)
///     .sink { print($0) }
///     .store(in: bag)
///
/// // Simple style
/// name.observeNext { print($0) }.dispose(in: bag)
///
/// // Update
/// name.value = "Bob"  // triggers all subscribers
/// ```
public final class Observable<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    private let subject: CurrentValueSubject<T, Never>
    private var subscriptions: [AnyCancellable] = []

    public init(_ value: T) {
        self._value = value
        self.subject = CurrentValueSubject(value)
    }

    /// Current value. Setting triggers all subscribers.
    public var value: T {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _value
        }
        set {
            lock.lock()
            _value = newValue
            lock.unlock()
            subject.send(newValue)
        }
    }

    /// Combine Publisher — emits current value immediately, then on changes.
    public var publisher: AnyPublisher<T, Never> {
        subject.eraseToAnyPublisher()
    }

    /// Subscribe with a closure. Emits current value immediately.
    /// Returns a Disposable for manual lifecycle management.
    @discardableResult
    public func observeNext(_ handler: @escaping (T) -> Void) -> Disposable {
        let cancellable = subject
            .sink(receiveValue: handler)
        return AnonymousDisposable { cancellable.cancel() }
    }

    /// Subscribe and deliver on a specific queue.
    @discardableResult
    public func observeNext(on queue: DispatchQueue, _ handler: @escaping (T) -> Void) -> Disposable {
        let cancellable = subject
            .receive(on: queue)
            .sink(receiveValue: handler)
        return AnonymousDisposable { cancellable.cancel() }
    }
}

// MARK: - Combine Bridge

extension Observable {
    /// Create an Observable from a Combine Publisher.
    /// The publisher must not fail (Error == Never).
    /// The subscription is retained for the lifetime of the Observable.
    public static func from<P: Publisher>(_ publisher: P, initial: T) -> Observable<T> where P.Output == T, P.Failure == Never {
        let observable = Observable(initial)
        let cancellable = publisher
            .sink { observable.value = $0 }
        observable.subscriptions.append(cancellable)
        return observable
    }
}

/// Convert any Combine Publisher to an Observable.
/// The subscription is retained for the lifetime of the Observable.
public func makeObservable<T>(_ publisher: AnyPublisher<T, Never>, initial: T) -> Observable<T> {
    return Observable.from(publisher, initial: initial)
}
