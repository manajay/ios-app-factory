import Foundation

/// Manages the execution of launch tasks with dependency resolution.
public actor LaunchTaskManager {
    public static let shared = LaunchTaskManager()

    private var tasks: [String: LaunchTask] = [:]
    private var completed: Set<String> = []
    private var isLaunched = false

    public init() {}

    /// Register a launch task.
    public func register(_ task: LaunchTask) {
        tasks[task.id] = task
    }

    /// Register multiple tasks.
    public func register(_ tasks: [LaunchTask]) {
        for task in tasks { register(task) }
    }

    /// Execute all registered tasks in priority order, respecting dependencies.
    public func launch() async {
        guard !isLaunched else { return }
        isLaunched = true

        let sorted = topologicalSort()
        for task in sorted {
            await waitForDependencies(task)
            await task.execute()
            completed.insert(task.id)
        }
    }

    /// Check if a specific task has completed.
    public func isCompleted(_ id: String) -> Bool {
        completed.contains(id)
    }

    /// Reset all state (useful for testing).
    public func reset() {
        tasks.removeAll()
        completed.removeAll()
        isLaunched = false
    }

    // MARK: - Private

    private func topologicalSort() -> [LaunchTask] {
        // Compute in-degree for each task (only counting dependencies within registered tasks)
        var inDegree: [String: Int] = [:]
        for task in tasks.values {
            if inDegree[task.id] == nil { inDegree[task.id] = 0 }
            for depId in task.dependencies where tasks[depId] != nil {
                inDegree[task.id, default: 0] += 1
            }
        }

        var result: [LaunchTask] = []
        var processed: Set<String> = []

        // Greedily pick the highest-priority (lowest raw value) ready task
        while result.count < tasks.count {
            let ready = tasks.values
                .filter { !processed.contains($0.id) && (inDegree[$0.id] ?? 0) == 0 }
                .sorted { $0.priority < $1.priority }

            guard let next = ready.first else { break } // cycle guard
            result.append(next)
            processed.insert(next.id)

            // Decrement in-degree for tasks that depend on `next`
            for task in tasks.values where !processed.contains(task.id) {
                if task.dependencies.contains(next.id) {
                    inDegree[task.id, default: 0] -= 1
                }
            }
        }

        return result
    }

    private func waitForDependencies(_ task: LaunchTask) async {
        for depId in task.dependencies {
            while !completed.contains(depId) {
                try? await Task.sleep(nanoseconds: 10_000_000) // 10ms
            }
        }
    }
}
