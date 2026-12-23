import Foundation

/// In-memory progress tracker. Progress is lost when the process exits.
/// Useful for testing and short-lived sessions.
public actor InMemoryProgressTracker<ItemID: Hashable & Codable & Sendable>: ProgressTracking {
    private var entries: [ItemID: ProgressEntry<ItemID>] = [:]

    public init() {}

    public func start(id: ItemID, totalSteps: Int) async {
        entries[id] = ProgressEntry(id: id, totalSteps: totalSteps)
    }

    public func advance(id: ItemID) async {
        await advance(id: id, by: 1)
    }

    public func advance(id: ItemID, by steps: Int) async {
        guard var entry = entries[id] else { return }
        let newSteps = min(entry.completedSteps + steps, entry.totalSteps)
        entry = ProgressEntry(
            id: entry.id,
            completedSteps: newSteps,
            totalSteps: entry.totalSteps,
            lastUpdated: Date(),
            metadata: entry.metadata
        )
        entries[id] = entry
    }

    public func update(id: ItemID, completedSteps: Int, metadata: [String: String]) async {
        guard var entry = entries[id] else { return }
        let clampedSteps = min(max(0, completedSteps), entry.totalSteps)
        entry = ProgressEntry(
            id: entry.id,
            completedSteps: clampedSteps,
            totalSteps: entry.totalSteps,
            lastUpdated: Date(),
            metadata: metadata
        )
        entries[id] = entry
    }

    public func entry(for id: ItemID) async -> ProgressEntry<ItemID>? {
        entries[id]
    }

    public func allEntries() async -> [ProgressEntry<ItemID>] {
        Array(entries.values)
    }

    public func remove(id: ItemID) async {
        entries.removeValue(forKey: id)
    }

    public func removeAll() async {
        entries.removeAll()
    }
}
