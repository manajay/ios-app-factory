import Foundation

/// A progress entry tracking completion state for an identifiable item.
public struct ProgressEntry<ItemID: Hashable & Codable & Sendable>: Codable, Equatable, Sendable {
    public let id: ItemID
    public let completedSteps: Int
    public let totalSteps: Int
    public let lastUpdated: Date
    public let metadata: [String: String]

    public init(
        id: ItemID,
        completedSteps: Int = 0,
        totalSteps: Int,
        lastUpdated: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.completedSteps = completedSteps
        self.totalSteps = totalSteps
        self.lastUpdated = lastUpdated
        self.metadata = metadata
    }

    /// Progress as a fraction from 0.0 to 1.0.
    public var fractionCompleted: Double {
        guard totalSteps > 0 else { return 0 }
        return Double(completedSteps) / Double(totalSteps)
    }

    /// Whether all steps are completed.
    public var isCompleted: Bool {
        completedSteps >= totalSteps
    }
}

/// Protocol for tracking progress of identifiable items.
public protocol ProgressTracking: Sendable {
    associatedtype ItemID: Hashable & Codable & Sendable

    /// Start or reset tracking for an item.
    func start(id: ItemID, totalSteps: Int) async

    /// Advance progress by one step.
    func advance(id: ItemID) async

    /// Advance progress by multiple steps.
    func advance(id: ItemID, by steps: Int) async

    /// Set progress to a specific step count.
    func update(id: ItemID, completedSteps: Int, metadata: [String: String]) async

    /// Get the current progress entry for an item.
    func entry(for id: ItemID) async -> ProgressEntry<ItemID>?

    /// Get all tracked progress entries.
    func allEntries() async -> [ProgressEntry<ItemID>]

    /// Remove tracking for an item.
    func remove(id: ItemID) async

    /// Remove all tracked items.
    func removeAll() async
}
