import Foundation

/// A thread-safe, one-shot flag with callback queues.
///
/// Inspired by Signal iOS's `ReadyFlag` — a primitive for phased startup
/// that prevents main thread stampede and watchdog kills.
///
/// Usage:
/// ```swift
/// let flag = ReadyFlag(name: "DatabaseReady")
///
/// // Register callbacks (before or after flag is set)
/// flag.runNowOrWhenReady { print("database is ready") }
///
/// // Set the flag (fires all queued callbacks)
/// flag.set()
/// ```
public final class ReadyFlag {

    public let name: String

    private let lock = NSLock()
    private var _isSet = false

    private var willBecomeReadyTasks: [ReadyTask] = []
    private var didBecomeReadySyncTasks: [ReadyTask] = []
    private var didBecomeReadyAsyncTasks: [ReadyTask] = []

    /// Async stagger interval to prevent main thread stampede (Signal: 25ms).
    public var asyncStaggerInterval: TimeInterval = 0.025

    public init(name: String) {
        self.name = name
    }

    // MARK: - State

    /// Whether the flag has been set. Thread-safe, lock-free read.
    public var isSet: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isSet
    }

    // MARK: - Set

    /// Set the flag, firing all queued callbacks.
    ///
    /// - Sync tasks fire immediately on the calling thread.
    /// - Async tasks fire with staggered delays to prevent watchdog kills.
    public func set() {
        lock.lock()
        guard !_isSet else { lock.unlock(); return }
        _isSet = true

        let willTasks = willBecomeReadyTasks
        let syncTasks = didBecomeReadySyncTasks
        let asyncTasks = didBecomeReadyAsyncTasks
        willBecomeReadyTasks = []
        didBecomeReadySyncTasks = []
        didBecomeReadyAsyncTasks = []
        lock.unlock()

        // "will" tasks run first (inline)
        for task in willTasks { task.run() }
        // "sync" tasks run next (inline)
        for task in syncTasks { task.run() }
        // "async" tasks run with stagger to avoid stampede
        for (index, task) in asyncTasks.enumerated() {
            let delay = Double(index) * asyncStaggerInterval
            if delay == 0 {
                task.run()
            } else {
                DispatchQueue.global().asyncAfter(deadline: .now() + delay) { task.run() }
            }
        }
    }

    // MARK: - Callback Registration

    /// Run immediately if flag is set, or queue for later.
    /// Runs before sync/async tasks during flag transition.
    public func runNowOrWhenWillBecomeReady(_ task: @escaping () -> Void) {
        lock.lock()
        if _isSet {
            lock.unlock()
            task()
            return
        }
        willBecomeReadyTasks.append(ReadyTask(task))
        lock.unlock()
    }

    /// Run immediately if flag is set, or queue for sync delivery.
    public func runNowOrWhenDidBecomeReadySync(_ task: @escaping () -> Void) {
        lock.lock()
        if _isSet {
            lock.unlock()
            task()
            return
        }
        didBecomeReadySyncTasks.append(ReadyTask(task))
        lock.unlock()
    }

    /// Run immediately if flag is set, or queue for async staggered delivery.
    public func runNowOrWhenDidBecomeReadyAsync(_ task: @escaping () -> Void) {
        lock.lock()
        if _isSet {
            lock.unlock()
            task()
            return
        }
        didBecomeReadyAsyncTasks.append(ReadyTask(task))
        lock.unlock()
    }
}

// MARK: - ReadyTask

private final class ReadyTask {
    private let body: () -> Void

    init(_ body: @escaping () -> Void) {
        self.body = body
    }

    func run() { body() }
}
