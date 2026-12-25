import Foundation

/// Protocol for app widgets.
///
/// A Widget represents a modular capability or feature that can be registered
/// and discovered at runtime. Widgets can provide UI elements, background tasks,
/// data sources, or any other app extension point.
///
/// Widgets are different from FeatureModules:
/// - FeatureModule: Registers services and routes for a business domain
/// - Widget: Provides a specific capability (UI widget, data source, action)
///
/// Example:
/// ```swift
/// final class WeatherWidget: Widget {
///     static let identifier = "weather"
///     static let version = "1.0.0"
///
///     var capabilities: [WidgetCapability] {
///         return [.ui(kind: .homeScreen), .data(kind: .provider)]
///     }
///
///     func onLoad(context: WidgetContext) {
///         // Setup weather data fetching
///     }
///
///     func onUnload() {
///         // Cleanup
///     }
/// }
/// ```
public protocol Widget: AnyObject {
    /// Unique identifier for this widget
    static var identifier: String { get }

    /// Version string (semver)
    static var version: String { get }

    /// Capabilities this widget provides
    var capabilities: [WidgetCapability] { get }

    /// Called when the widget is loaded into the registry
    func onLoad(context: WidgetContext)

    /// Called when the widget is unloaded
    func onUnload()

    /// Called when the widget receives an event
    func onEvent(_ event: WidgetEvent)
}

/// Default implementations
public extension Widget {
    static var version: String { "1.0.0" }
    var capabilities: [WidgetCapability] { [] }
    func onUnload() {}
    func onEvent(_ event: WidgetEvent) {}
}

/// Describes what a widget can do
public enum WidgetCapability: Equatable {
    /// Widget provides a home screen widget (iOS WidgetKit)
    case homeScreen

    /// Widget provides a UI component
    case component(name: String)

    /// Widget provides a data source
    case dataProvider(type: String)

    /// Widget provides an action (e.g., share extension)
    case action(name: String)

    /// Widget provides a background task
    case backgroundTask(identifier: String)

    /// Widget provides a notification handler
    case notificationHandler
}

/// Context provided to widgets during lifecycle events
public struct WidgetContext {
    /// The DI container for resolving services
    public let container: Container

    /// The widget registry for cross-widget communication
    public let registry: WidgetRegistry

    /// Configuration parameters for this widget
    public let configuration: [String: Any]

    public init(container: Container, registry: WidgetRegistry, configuration: [String: Any] = [:]) {
        self.container = container
        self.registry = registry
        self.configuration = configuration
    }

    /// Type-safe configuration access
    public func value<T>(forKey key: String) -> T? {
        return configuration[key] as? T
    }
}

/// Events that can be sent to widgets
public enum WidgetEvent {
    /// App entered foreground
    case appForeground

    /// App entered background
    case appBackground

    /// User interaction with the widget
    case userInteraction(params: [String: Any])

    /// Custom event from another widget or the host app
    case custom(name: String, data: Any?)

    /// Periodic refresh
    case refresh
}
