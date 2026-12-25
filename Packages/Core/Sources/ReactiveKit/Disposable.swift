import Foundation

public protocol Disposable {
    func dispose()
}

public final class AnonymousDisposable: Disposable {
    private let lock = NSLock()
    private var isDisposed = false
    private let disposeAction: () -> Void

    public init(_ dispose: @escaping () -> Void) {
        self.disposeAction = dispose
    }

    public func dispose() {
        lock.lock()
        defer { lock.unlock() }
        guard !isDisposed else { return }
        isDisposed = true
        disposeAction()
    }
}

public final class CompositeDisposable: Disposable {
    private let lock = NSLock()
    private var disposables: [Disposable] = []

    public init() {}

    public func add(_ disposable: Disposable) {
        lock.lock()
        defer { lock.unlock() }
        disposables.append(disposable)
    }

    public func dispose() {
        lock.lock()
        let items = disposables
        disposables.removeAll()
        lock.unlock()
        items.forEach { $0.dispose() }
    }
}

/// A collection that automatically disposes all added disposables when deallocated.
/// Similar to RxSwift's DisposeBag.
public final class DisposeBag: Disposable {
    private let composite = CompositeDisposable()

    public init() {}

    /// Add a disposable to the bag
    public func add(_ disposable: Disposable) {
        composite.add(disposable)
    }

    /// Dispose all contained disposables
    public func dispose() {
        composite.dispose()
    }

    deinit {
        dispose()
    }
}

/// Operator to add disposable to a dispose bag (RxSwift-compatible)
extension Disposable {
    public func dispose(in bag: DisposeBag) {
        bag.add(self)
    }
}
