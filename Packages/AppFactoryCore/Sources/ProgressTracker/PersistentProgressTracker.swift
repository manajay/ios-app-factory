import Foundation

/// A progress tracker that persists entries to disk as JSON.
/// Survives app restarts.
public actor PersistentProgressTracker<ItemID: Hashable & Codable & Sendable>: ProgressTracking {
    private let storage: ProgressStorage<ItemID>
    private var entries: [ItemID: ProgressEntry<ItemID>] = [:]

    public init(storageDirectory: URL) {
        self.storage = ProgressStorage(directory: storageDirectory)
    }

    /// Load persisted entries from disk.
    public func loadFromDisk() async {
        entries = storage.readAll()
    }

    public func start(id: ItemID, totalSteps: Int) async {
        entries[id] = ProgressEntry(id: id, totalSteps: totalSteps)
        save(id: id)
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
        save(id: id)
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
        save(id: id)
    }

    public func entry(for id: ItemID) async -> ProgressEntry<ItemID>? {
        entries[id]
    }

    public func allEntries() async -> [ProgressEntry<ItemID>] {
        Array(entries.values)
    }

    public func remove(id: ItemID) async {
        entries.removeValue(forKey: id)
        storage.remove(id: id)
    }

    public func removeAll() async {
        entries.removeAll()
        storage.removeAll()
    }

    private func save(id: ItemID) {
        guard let entry = entries[id] else { return }
        storage.write(entry)
    }
}

// MARK: - Storage

final class ProgressStorage<ItemID: Hashable & Codable & Sendable>: @unchecked Sendable {
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let lock = NSLock()

    init(directory: URL) {
        self.directory = directory
    }

    func write<E: Codable>(_ entry: ProgressEntry<E>) {
        lock.lock()
        defer { lock.unlock() }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = fileURL(for: entry.id)
            let data = try encoder.encode(entry)
            try data.write(to: url, options: .atomic)
        } catch {
            // Silently fail — progress tracking should not crash the app
        }
    }

    func readAll<E: Codable>() -> [E: ProgressEntry<E>] {
        lock.lock()
        defer { lock.unlock() }
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return [:] }
        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        var result: [E: ProgressEntry<E>] = [:]
        for url in files where url.pathExtension == "json" {
            let data = try? Data(contentsOf: url)
            if let entry: ProgressEntry<E> = data.flatMap({ try? decoder.decode(ProgressEntry<E>.self, from: $0) }) {
                result[entry.id] = entry
            }
        }
        return result
    }

    func remove<E: Codable>(id: E) {
        lock.lock()
        defer { lock.unlock() }
        let url = fileURL(for: id)
        try? FileManager.default.removeItem(at: url)
    }

    func removeAll() {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: directory)
    }

    private func fileURL<E: Codable>(for id: E) -> URL {
        let idString = String(describing: id).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "unknown"
        return directory.appendingPathComponent("\(idString).json")
    }
}
