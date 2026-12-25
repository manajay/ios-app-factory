import Foundation

public final class Signal<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var subscribers: [UUID: (T) -> Void] = [:]

    public init() {}

    public func emit(_ value: T) {
        lock.lock()
        let handlers = subscribers.values
        lock.unlock()
        handlers.forEach { $0(value) }
    }

    public func subscribe(_ handler: @escaping (T) -> Void) -> Disposable {
        let id = UUID()
        lock.lock()
        subscribers[id] = handler
        lock.unlock()
        return AnonymousDisposable { [weak self] in
            self?.lock.lock()
            self?.subscribers.removeValue(forKey: id)
            self?.lock.unlock()
        }
    }
}
