import Foundation

/// Entry point for configuring and running app launch tasks.
public final class AppBootstrap {
    private let manager: LaunchTaskManager
    private var pending: [LaunchTask] = []

    public init(manager: LaunchTaskManager = .shared) {
        self.manager = manager
    }

    /// Register a task.
    public func add(_ task: LaunchTask) -> AppBootstrap {
        pending.append(task)
        return self
    }

    /// Register multiple tasks.
    public func add(_ tasks: [LaunchTask]) -> AppBootstrap {
        pending.append(contentsOf: tasks)
        return self
    }

    /// Execute all tasks.
    public func launch() async {
        await manager.register(pending)
        pending.removeAll()
        await manager.launch()
    }
}
