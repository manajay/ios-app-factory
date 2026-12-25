import Foundation

/// Priority levels for launch tasks.
public enum LaunchPriority: Int, Comparable {
    case critical = 0   // Must complete before anything else
    case high = 10
    case normal = 50
    case low = 100
    case lazy = 999     // Deferred until needed

    public static func < (lhs: LaunchPriority, rhs: LaunchPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A task that runs during app launch.
public protocol LaunchTask: AnyObject, Sendable {
    /// Unique identifier for this task.
    var id: String { get }

    /// When this task should run relative to other tasks.
    var priority: LaunchPriority { get }

    /// IDs of tasks that must complete before this one starts.
    var dependencies: [String] { get }

    /// Execute the task.
    func execute() async
}

public extension LaunchTask {
    var priority: LaunchPriority { .normal }
    var dependencies: [String] { [] }
}
