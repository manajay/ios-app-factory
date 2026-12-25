import Foundation

/// A point-in-time snapshot of application state, useful for debugging
/// and crash context.
public struct AppStateSnapshot<Snapshot: Codable & Sendable>: Codable, Sendable {
    public let timestamp: Date
    public let state: Snapshot

    public init(timestamp: Date = Date(), state: Snapshot) {
        self.timestamp = timestamp
        self.state = state
    }
}

/// Captures and persists state snapshots for post-mortem analysis.
public actor AppStateSnapshotStore<Snapshot: Codable & Sendable> {
    private let maxSnapshots: Int
    private var snapshots: [AppStateSnapshot<Snapshot>] = []

    public init(maxSnapshots: Int = 5) {
        self.maxSnapshots = max(1, maxSnapshots)
    }

    public func capture(_ state: Snapshot) {
        snapshots.append(AppStateSnapshot(state: state))
        if snapshots.count > maxSnapshots {
            snapshots.removeFirst(snapshots.count - maxSnapshots)
        }
    }

    public func all() -> [AppStateSnapshot<Snapshot>] {
        snapshots
    }

    public func latest() -> AppStateSnapshot<Snapshot>? {
        snapshots.last
    }

    public func clear() {
        snapshots.removeAll()
    }
}
