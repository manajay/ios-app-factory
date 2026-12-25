import Foundation

/// Registry for managing widgets.
///
/// WidgetRegistry handles:
/// - Widget registration and discovery
/// - Lifecycle management (load/unload)
/// - Event broadcasting to widgets
/// - Capability queries
///
/// Usage:
/// ```swift
/// let registry = WidgetRegistry.shared
/// try registry.register(WeatherWidget())
/// try registry.load("weather")
///
/// // Find widgets by capability
/// let homeScreenWidgets = registry.widgets(for: .homeScreen)
///
/// // Broadcast event to all loaded widgets
/// registry.broadcast(.refresh)
/// ```
public final class WidgetRegistry {
    public static let shared = WidgetRegistry()

    private let lock = NSLock()
    private var widgets: [String: Widget] = [:]
    private var loadedWidgets: Set<String> = []
    private var contexts: [String: WidgetContext] = [:]
    private let container: Container

    public init(container: Container = .shared) {
        self.container = container
    }

    // MARK: - Registration

    /// Register a widget
    public func register(_ widget: Widget) throws {
        lock.lock()
        defer { lock.unlock() }

        let id = type(of: widget).identifier
        guard widgets[id] == nil else {
            throw WidgetError.duplicateRegistration(id)
        }

        widgets[id] = widget
    }

    /// Unregister a widget (also unloads if loaded)
    public func unregister(_ identifier: String) {
        lock.lock()
        defer { lock.unlock() }

        if loadedWidgets.contains(identifier) {
            widgets[identifier]?.onUnload()
            loadedWidgets.remove(identifier)
            contexts.removeValue(forKey: identifier)
        }
        widgets.removeValue(forKey: identifier)
    }

    // MARK: - Lifecycle

    /// Load a widget by identifier
    public func load(_ identifier: String, configuration: [String: Any] = [:]) throws {
        lock.lock()
        defer { lock.unlock() }

        guard let widget = widgets[identifier] else {
            throw WidgetError.notFound(identifier)
        }

        guard !loadedWidgets.contains(identifier) else { return }

        let context = WidgetContext(container: container, registry: self, configuration: configuration)
        contexts[identifier] = context
        widget.onLoad(context: context)
        loadedWidgets.insert(identifier)
    }

    /// Unload a widget
    public func unload(_ identifier: String) {
        lock.lock()
        defer { lock.unlock() }

        guard loadedWidgets.contains(identifier),
              let widget = widgets[identifier] else { return }

        widget.onUnload()
        loadedWidgets.remove(identifier)
        contexts.removeValue(forKey: identifier)
    }

    /// Load all registered widgets
    public func loadAll() throws {
        let ids = registeredIdentifiers
        for id in ids {
            try load(id)
        }
    }

    /// Unload all widgets
    public func unloadAll() {
        lock.lock()
        let ids = loadedWidgets
        lock.unlock()

        for id in ids {
            unload(id)
        }
    }

    // MARK: - Queries

    /// Get a widget by identifier
    public func widget(_ identifier: String) -> Widget? {
        lock.lock()
        defer { lock.unlock() }
        return widgets[identifier]
    }

    /// Get a loaded widget by identifier
    public func loadedWidget(_ identifier: String) -> Widget? {
        lock.lock()
        defer { lock.unlock() }
        guard loadedWidgets.contains(identifier) else { return nil }
        return widgets[identifier]
    }

    /// Check if a widget is registered
    public func isRegistered(_ identifier: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return widgets[identifier] != nil
    }

    /// Check if a widget is loaded
    public func isLoaded(_ identifier: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return loadedWidgets.contains(identifier)
    }

    /// Get all registered widget identifiers
    public var registeredIdentifiers: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(widgets.keys)
    }

    /// Get all loaded widget identifiers
    public var loadedIdentifiers: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(loadedWidgets)
    }

    /// Find widgets with a specific capability
    public func widgets(for capability: WidgetCapability) -> [Widget] {
        lock.lock()
        defer { lock.unlock() }

        return widgets.values.filter { widget in
            widget.capabilities.contains(capability)
        }
    }

    // MARK: - Events

    /// Broadcast an event to all loaded widgets
    public func broadcast(_ event: WidgetEvent) {
        lock.lock()
        let loaded = Array(loadedWidgets)
        lock.unlock()

        for id in loaded {
            widgets[id]?.onEvent(event)
        }
    }

    /// Send an event to a specific widget
    public func send(_ event: WidgetEvent, to identifier: String) {
        lock.lock()
        defer { lock.unlock() }

        guard loadedWidgets.contains(identifier) else { return }
        widgets[identifier]?.onEvent(event)
    }
}

// MARK: - Errors

public enum WidgetError: Error, Equatable {
    case duplicateRegistration(String)
    case notFound(String)
    case notLoaded(String)
}

extension WidgetError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .duplicateRegistration(let id):
            return "Widget '\(id)' is already registered"
        case .notFound(let id):
            return "Widget '\(id)' not found"
        case .notLoaded(let id):
            return "Widget '\(id)' is not loaded"
        }
    }
}
