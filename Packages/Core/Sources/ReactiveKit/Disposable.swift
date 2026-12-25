import Foundation
import Combine

/// A resource that can be released/cancelled.
public protocol Disposable {
    func dispose()
}

/// A disposable backed by a closure. Thread-safe, called at most once.
public final class AnonymousDisposable: Disposable {
    private let lock = NSLock()
    private var isDisposed = false
    private var disposeAction: (() -> Void)?

    public init(_ dispose: @escaping () -> Void) {
        self.disposeAction = dispose
    }

    public func dispose() {
        lock.lock()
        guard !isDisposed else { lock.unlock(); return }
        isDisposed = true
        let action = disposeAction
        disposeAction = nil
        lock.unlock()
        action?()
    }
}

/// Auto-disposing bag that works with both Combine and Observable subscriptions.
///
/// Wraps `Set<AnyCancellable>` for Combine, and provides `.add()` for custom Disposables.
public final class DisposeBag {
    private var cancellables = Set<AnyCancellable>()
    private let lock = NSLock()

    public init() {}

    /// Store a Combine cancellable
    public func store(_ cancellable: AnyCancellable) {
        lock.lock()
        cancellables.insert(cancellable)
        lock.unlock()
    }

    /// Store a custom Disposable (wrapped as AnyCancellable)
    public func store(_ disposable: Disposable) {
        store(AnyCancellable { disposable.dispose() })
    }

    /// Store using Combine's native syntax: `sink { }.store(in: bag)`
    public func insert(_ cancellable: AnyCancellable) {
        store(cancellable)
    }

    /// Cancel all subscriptions
    public func cancelAll() {
        lock.lock()
        let snapshot = cancellables
        cancellables.removeAll()
        lock.unlock()
        snapshot.forEach { $0.cancel() }
    }

    deinit {
        cancelAll()
    }
}

/// Operator: `disposable.dispose(in: bag)`
extension Disposable {
    public func dispose(in bag: DisposeBag) {
        bag.store(self)
    }
}

/// Combine bridge: `anyCancellable.store(in: bag)`
extension AnyCancellable {
    public func store(in bag: DisposeBag) {
        bag.store(self)
    }
}
