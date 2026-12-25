import Foundation

/// Protocol for app plugins.
///
/// A Plugin represents an independently loadable module that extends the app's
/// functionality. Unlike FeatureModules (which are always compiled in), Plugins
/// can be:
/// - Loaded/unloaded at runtime
/// - Distributed as separate frameworks/bundles
/// - Conditionally loaded based on configuration
///
/// Plugin vs FeatureModule:
/// - FeatureModule: Compiled-in business domain with routes + services
/// - Plugin: Dynamically loaded capability (analytics, crash reporting, etc.)
///
/// Example:
/// ```swift
/// final class AnalyticsPlugin: Plugin {
///     static let identifier = "analytics"
///     static let version = "2.1.0"
///
///     func onLoad(context: PluginContext) {
///         // Initialize analytics SDK
///     }
///
///     func track(event: String, properties: [String: Any]) {
///         // Track event
///     }
/// }
/// ```
public protocol Plugin: AnyObject {
    /// Unique identifier for this plugin
    static var identifier: String { get }

    /// Plugin version (semver)
    static var version: String { get }

    /// Priority for load order (higher = loaded first)
    static var priority: Int { get }

    /// Dependencies on other plugins (by identifier)
    static var dependencies: [String] { get }

    /// Called when the plugin is loaded
    func onLoad(context: PluginContext)

    /// Called when the plugin is unloaded
    func onUnload()

    /// Called when the plugin receives a message from another plugin
    func onMessage(_ message: PluginMessage) -> PluginMessage?
}

/// Default implementations
public extension Plugin {
    static var version: String { "1.0.0" }
    static var priority: Int { 0 }
    static var dependencies: [String] { [] }
    func onUnload() {}
    func onMessage(_ message: PluginMessage) -> PluginMessage? { return nil }
}

/// Context provided to plugins during lifecycle
public struct PluginContext {
    /// The DI container
    public let container: Container

    /// The plugin manager
    public let manager: PluginManager

    /// Plugin-specific configuration
    public let configuration: [String: Any]

    public init(container: Container, manager: PluginManager, configuration: [String: Any] = [:]) {
        self.container = container
        self.manager = manager
        self.configuration = configuration
    }

    /// Type-safe configuration access
    public func value<T>(forKey key: String) -> T? {
        return configuration[key] as? T
    }
}

/// Message sent between plugins
public struct PluginMessage {
    /// Message type/name
    public let type: String

    /// Sender plugin identifier
    public let sender: String

    /// Message payload
    public let payload: [String: Any]

    /// Target plugin (nil = broadcast)
    public let target: String?

    public init(
        type: String,
        sender: String,
        payload: [String: Any] = [:],
        target: String? = nil
    ) {
        self.type = type
        self.sender = sender
        self.payload = payload
        self.target = target
    }

    /// Type-safe payload access
    public func value<T>(forKey key: String) -> T? {
        return payload[key] as? T
    }
}

/// Plugin state
public enum PluginState: String {
    case unregistered
    case registered
    case loading
    case loaded
    case error
}
