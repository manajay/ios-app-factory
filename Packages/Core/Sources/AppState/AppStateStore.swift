import Foundation

/// A token returned by observation methods. The observation is active as long
/// as the token is retained; deallocate or call `cancel()` to stop observing.
public final class AppStateObserverToken: @unchecked Sendable {
    private let onCancel: () -> Void
    private let lock = NSLock()
    private var cancelled = false

    init(onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
    }

    public func cancel() {
        lock.lock()
        defer { lock.unlock() }
        guard !cancelled else { return }
        cancelled = true
        onCancel()
    }

    deinit {
        cancel()
    }
}

/// Centralized, observable state container. All reads and writes are
/// thread-safe. Observers are notified synchronously on the writer's thread.
public actor AppStateStore<State> {
    private var state: State
    private var observers: [UUID: (State) -> Void] = [:]

    public init(initialState: State) {
        self.state = initialState
    }

    /// Returns the current state.
    public func get() -> State {
        state
    }

    /// Mutates the state and notifies all observers with the new value.
    public func update(_ transform: (inout State) -> Void) {
        transform(&state)
        let current = state
        for observer in observers.values {
            observer(current)
        }
    }

    /// Replaces the state entirely and notifies observers.
    public func set(_ newState: State) {
        state = newState
        for observer in observers.values {
            observer(newState)
        }
    }

    /// Registers an observer. The returned token must be retained; the
    /// observation is removed when the token is cancelled or deallocated.
    public func observe(_ handler: @escaping (State) -> Void) -> AppStateObserverToken {
        let id = UUID()
        observers[id] = handler
        return AppStateObserverToken { [weak self] in
            Task { await self?.removeObserver(id: id) }
        }
    }

    private func removeObserver(id: UUID) {
        observers.removeValue(forKey: id)
    }
}
