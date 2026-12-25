import Foundation

public final class Observable<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    private var subscribers: [UUID: (T) -> Void] = [:]

    public init(_ value: T) {
        self._value = value
    }

    public var value: T {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _value
        }
        set {
            lock.lock()
            _value = newValue
            let handlers = subscribers.values
            lock.unlock()
            handlers.forEach { $0(newValue) }
        }
    }

    /// Subscribe to value changes. Emits current value immediately.
    public func subscribe(_ handler: @escaping (T) -> Void) -> Disposable {
        let id = UUID()
        lock.lock()
        subscribers[id] = handler
        let current = _value
        lock.unlock()
        handler(current) // emit current value on subscribe
        return AnonymousDisposable { [weak self] in
            self?.lock.lock()
            self?.subscribers.removeValue(forKey: id)
            self?.lock.unlock()
        }
    }

    /// Alias for subscribe (RxSwift-compatible API)
    public func observeNext(_ handler: @escaping (T) -> Void) -> Disposable {
        return subscribe(handler)
    }
}
