import Foundation

/// Provides access to shared storage between the main app and its extensions
/// (Widget, Share Extension, Notification Extension, etc.) via App Groups.
///
/// Both the main app and extensions must be configured with the same App Group
/// identifier in their entitlements (e.g. `group.com.example.myapp`).
///
/// Usage:
/// ```swift
/// // In the main app:
/// let container = SharedContainer(appGroup: "group.com.example.myapp")
/// try container.save(widgetData, forKey: "widget-data")
///
/// // In the widget extension:
/// let container = SharedContainer(appGroup: "group.com.example.myapp")
/// let data = try container.load(WidgetData.self, forKey: "widget-data")
/// ```
public final class SharedContainer {

    /// The App Group identifier.
    public let appGroup: String

    /// Shared UserDefaults for lightweight data.
    public let userDefaults: UserDefaults?

    /// Shared file directory URL for larger data.
    public let directoryURL: URL?

    // MARK: - Init

    /// - Parameter appGroup: The App Group identifier (e.g. "group.com.example.myapp").
    public init(appGroup: String) {
        self.appGroup = appGroup
        self.userDefaults = UserDefaults(suiteName: appGroup)
        self.directoryURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    /// Whether the App Group container is available.
    public var isAvailable: Bool {
        userDefaults != nil && directoryURL != nil
    }

    // MARK: - Codable Save/Load

    /// Save a Codable value to shared UserDefaults.
    public func save<T: Encodable>(_ value: T, forKey key: String) throws {
        guard let defaults = userDefaults else {
            throw SharedContainerError.containerUnavailable
        }
        let data = try JSONEncoder().encode(value)
        defaults.set(data, forKey: key)
    }

    /// Load a Codable value from shared UserDefaults.
    public func load<T: Decodable>(_ type: T.Type, forKey key: String) throws -> T {
        guard let defaults = userDefaults else {
            throw SharedContainerError.containerUnavailable
        }
        guard let data = defaults.data(forKey: key) else {
            throw SharedContainerError.keyNotFound(key)
        }
        return try JSONDecoder().decode(type, from: data)
    }

    /// Remove a value from shared UserDefaults.
    public func remove(forKey key: String) {
        userDefaults?.removeObject(forKey: key)
    }

    // MARK: - File Storage

    /// Save data to a file in the shared container.
    public func saveFile(_ data: Data, named filename: String) throws {
        guard let dir = directoryURL else {
            throw SharedContainerError.containerUnavailable
        }
        let url = dir.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
    }

    /// Load data from a file in the shared container.
    public func loadFile(named filename: String) throws -> Data {
        guard let dir = directoryURL else {
            throw SharedContainerError.containerUnavailable
        }
        let url = dir.appendingPathComponent(filename)
        return try Data(contentsOf: url)
    }

    /// Delete a file from the shared container.
    public func deleteFile(named filename: String) throws {
        guard let dir = directoryURL else {
            throw SharedContainerError.containerUnavailable
        }
        let url = dir.appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Check if a file exists in the shared container.
    public func fileExists(named filename: String) -> Bool {
        guard let dir = directoryURL else { return false }
        return FileManager.default.fileExists(atPath: dir.appendingPathComponent(filename).path)
    }

    /// List all files in the shared container.
    public func listFiles() -> [String] {
        guard let dir = directoryURL else { return [] }
        return (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil
        ).map(\.lastPathComponent)) ?? []
    }
}

// MARK: - Errors

public enum SharedContainerError: Error, Equatable {
    case containerUnavailable
    case keyNotFound(String)
}
