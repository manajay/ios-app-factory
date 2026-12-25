import Foundation

/// Manager for plugin registration, discovery, lifecycle, and messaging.
///
/// PluginManager handles:
/// - Plugin registration with dependency resolution
/// - Ordered loading based on priority and dependencies
/// - Inter-plugin messaging
/// - Dynamic plugin loading (from bundles)
///
/// Usage:
/// ```swift
/// let manager = PluginManager.shared
///
/// // Register plugins
/// try manager.register(AnalyticsPlugin())
/// try manager.register(CrashReporterPlugin())
///
/// // Load all plugins (respects dependencies + priority)
/// try manager.loadAll()
///
/// // Send message to a specific plugin
/// let response = manager.send(PluginMessage(
///     type: "track",
///     sender: "app",
///     payload: ["event": "launch"],
///     target: "analytics"
/// ))
///
/// // Broadcast to all plugins
/// manager.broadcast(PluginMessage(type: "appDidLaunch", sender: "app"))
/// ```
public final class PluginManager {
    public static let shared = PluginManager()

    private let lock = NSLock()
    private var plugins: [String: Plugin] = [:]
    private var states: [String: PluginState] = [:]
    private var contexts: [String: PluginContext] = [:]
    private var configurations: [String: [String: Any]] = [:]
    private let container: Container

    public init(container: Container = .shared) {
        self.container = container
    }

    // MARK: - Registration

    /// Register a plugin with optional configuration
    public func register(_ plugin: Plugin, configuration: [String: Any] = [:]) throws {
        lock.lock()
        defer { lock.unlock() }

        let id = type(of: plugin).identifier
        guard plugins[id] == nil else {
            throw PluginError.duplicateRegistration(id)
        }

        plugins[id] = plugin
        states[id] = .registered
        configurations[id] = configuration
    }

    /// Unregister a plugin (also unloads if loaded)
    public func unregister(_ identifier: String) {
        lock.lock()
        defer { lock.unlock() }

        if states[identifier] == .loaded {
            plugins[identifier]?.onUnload()
        }
        plugins.removeValue(forKey: identifier)
        states.removeValue(forKey: identifier)
        contexts.removeValue(forKey: identifier)
        configurations.removeValue(forKey: identifier)
    }

    // MARK: - Lifecycle

    /// Load a specific plugin and its dependencies
    public func load(_ identifier: String) throws {
        lock.lock()

        guard let plugin = plugins[identifier] else {
            lock.unlock()
            throw PluginError.notFound(identifier)
        }

        guard states[identifier] != .loaded else {
            lock.unlock()
            return
        }

        states[identifier] = .loading
        lock.unlock()

        // Load dependencies first
        for depId in type(of: plugin).dependencies {
            if states[depId] != .loaded {
                try load(depId)
            }
        }

        // Load this plugin
        let config = configurations[identifier] ?? [:]
        let context = PluginContext(container: container, manager: self, configuration: config)

        lock.lock()
        contexts[identifier] = context
        lock.unlock()

        do {
            plugin.onLoad(context: context)
            lock.lock()
            states[identifier] = .loaded
            lock.unlock()
        } catch {
            lock.lock()
            states[identifier] = .error
            lock.unlock()
            throw PluginError.loadFailed(identifier, error)
        }
    }

    /// Load all registered plugins in dependency/priority order
    public func loadAll() throws {
        let ordered = sortedForLoading()
        for id in ordered {
            try load(id)
        }
    }

    /// Unload a specific plugin
    public func unload(_ identifier: String) {
        lock.lock()
        guard states[identifier] == .loaded, let plugin = plugins[identifier] else {
            lock.unlock()
            return
        }
        lock.unlock()

        plugin.onUnload()

        lock.lock()
        states[identifier] = .registered
        contexts.removeValue(forKey: identifier)
        lock.unlock()
    }

    /// Unload all plugins (in reverse priority order)
    public func unloadAll() {
        let ordered = sortedForLoading().reversed()
        for id in ordered {
            unload(id)
        }
    }

    // MARK: - Queries

    /// Get a plugin by identifier
    public func plugin(_ identifier: String) -> Plugin? {
        lock.lock()
        defer { lock.unlock() }
        return plugins[identifier]
    }

    /// Get a typed plugin
    public func plugin<T: Plugin>(_ type: T.Type) -> T? {
        lock.lock()
        defer { lock.unlock() }
        let id = T.identifier
        return plugins[id] as? T
    }

    /// Get plugin state
    public func state(_ identifier: String) -> PluginState {
        lock.lock()
        defer { lock.unlock() }
        return states[identifier] ?? .unregistered
    }

    /// Check if a plugin is loaded
    public func isLoaded(_ identifier: String) -> Bool {
        return state(identifier) == .loaded
    }

    /// Get all registered plugin identifiers
    public var registeredIdentifiers: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(plugins.keys)
    }

    /// Get all loaded plugin identifiers
    public var loadedIdentifiers: [String] {
        lock.lock()
        defer { lock.unlock() }
        return states.compactMap { $0.value == .loaded ? $0.key : nil }
    }

    // MARK: - Messaging

    /// Send a message to a specific plugin
    public func send(_ message: PluginMessage) -> PluginMessage? {
        lock.lock()
        guard let target = message.target,
              states[target] == .loaded,
              let plugin = plugins[target] else {
            lock.unlock()
            return nil
        }
        lock.unlock()

        return plugin.onMessage(message)
    }

    /// Broadcast a message to all loaded plugins
    public func broadcast(_ message: PluginMessage) {
        lock.lock()
        let loaded = states.compactMap { $0.value == .loaded ? $0.key : nil }
        lock.unlock()

        for id in loaded {
            plugins[id]?.onMessage(message)
        }
    }

    // MARK: - Private

    /// Sort plugins by dependencies and priority for loading order
    private func sortedForLoading() -> [String] {
        lock.lock()
        let allIds = Array(plugins.keys)
        lock.unlock()

        // Simple topological sort + priority
        var sorted: [String] = []
        var visited: Set<String> = []

        func visit(_ id: String) {
            guard !visited.contains(id) else { return }
            visited.insert(id)

            if let plugin = plugins[id] {
                for dep in type(of: plugin).dependencies {
                    visit(dep)
                }
            }

            sorted.append(id)
        }

        // Sort by priority first (higher priority first)
        let byPriority = allIds.sorted { a, b in
            let pa = plugins[a].map { type(of: $0).priority } ?? 0
            let pb = plugins[b].map { type(of: $0).priority } ?? 0
            return pa > pb
        }

        for id in byPriority {
            visit(id)
        }

        return sorted
    }
}

// MARK: - Errors

public enum PluginError: Error {
    case duplicateRegistration(String)
    case notFound(String)
    case loadFailed(String, Error)
    case cyclicDependency([String])
}

extension PluginError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .duplicateRegistration(let id):
            return "Plugin '\(id)' is already registered"
        case .notFound(let id):
            return "Plugin '\(id)' not found"
        case .loadFailed(let id, let error):
            return "Failed to load plugin '\(id)': \(error.localizedDescription)"
        case .cyclicDependency(let chain):
            return "Cyclic dependency detected: \(chain.joined(separator: " → "))"
        }
    }
}
