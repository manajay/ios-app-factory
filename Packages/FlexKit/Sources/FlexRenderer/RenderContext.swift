import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The render context carries state, props, styles, and event handlers through the
/// rendering tree. It is the "environment" that the FlexViewBuilder consults when it
/// resolves bindings and template strings.
///
/// The context is a reference type so it can hold a parent reference without
/// recursive-value-type issues, and so that state mutations are visible across
/// the tree.
public final class RenderContext: @unchecked Sendable {
    /// The component props (read-only inputs).
    public let props: [String: IRValue]

    /// Shared mutable state store.
    public let state: RenderStateStore

    /// The style definitions from the IR.
    public let styles: [String: Style]

    /// The binding map from the IR.
    public let bindings: [String: IRBinding]

    /// Event handler callbacks registered by the host.
    public let eventHandlers: EventHandlerRegistry

    /// An optional parent context (for nested components / loops).
    public let parent: RenderContext?

    /// Loop variables (item + index) when rendering inside a loop.
    public let loopVars: [String: IRValue]

    public init(
        props: [String: IRValue] = [:],
        state: RenderStateStore = RenderStateStore(),
        styles: [String: Style] = [:],
        bindings: [String: IRBinding] = [:],
        eventHandlers: EventHandlerRegistry = EventHandlerRegistry(),
        parent: RenderContext? = nil,
        loopVars: [String: IRValue] = [:]
    ) {
        self.props = props
        self.state = state
        self.styles = styles
        self.bindings = bindings
        self.eventHandlers = eventHandlers
        self.parent = parent
        self.loopVars = loopVars
    }

    /// Creates a child context for a loop iteration.
    public func loopContext(item: IRValue, index: Int, itemName: String, indexName: String) -> RenderContext {
        var vars = loopVars
        vars[itemName] = item
        vars[indexName] = .int(index)
        return RenderContext(
            props: props,
            state: state,
            styles: styles,
            bindings: bindings,
            eventHandlers: eventHandlers,
            parent: self,
            loopVars: vars
        )
    }

    /// Resolves a value by name, looking in loop vars → state → props.
    public func resolve(_ name: String) -> IRValue? {
        if let v = loopVars[name] { return v }
        if let v = state.get(name) { return v }
        if let v = props[name] { return v }
        if let p = parent { return p.resolve(name) }
        return nil
    }

    /// Resolves a binding defined in the IR binding map.
    public func resolveBinding(_ key: String) -> IRValue? {
        guard let binding = bindings[key] else { return nil }
        switch binding.source {
        case .props: return props[binding.key]
        case .state: return state.get(binding.key)
        case .styles: return styles[binding.key].map { .object($0) }
        case .computed: return resolve(binding.key)
        }
    }
}

// MARK: - RenderStateStore

/// A thread-safe, reference-type store for component state.
///
/// State values are keyed by name. Mutations trigger the `onChange` callback
/// (if set) so the renderer can schedule a re-render.
public final class RenderStateStore: @unchecked Sendable {
    private var values: [String: IRValue]
    private let lock = NSLock()
    private let onChange: (@Sendable (String, IRValue) -> Void)?

    public init(initial: [String: IRValue] = [:], onChange: (@Sendable (String, IRValue) -> Void)? = nil) {
        self.values = initial
        self.onChange = onChange
    }

    /// Gets the current value for a state key.
    public func get(_ key: String) -> IRValue? {
        lock.lock()
        defer { lock.unlock() }
        return values[key]
    }

    /// Sets the value for a state key and fires the onChange callback.
    public func set(_ key: String, value: IRValue) {
        lock.lock()
        values[key] = value
        lock.unlock()
        onChange?(key, value)
    }

    /// Returns a snapshot of all state values.
    public func snapshot() -> [String: IRValue] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }

    /// Initializes state from `StateDefinition` array.
    public static func fromDefinitions(_ defs: [StateDefinition]) -> RenderStateStore {
        var initial: [String: IRValue] = [:]
        for def in defs {
            initial[def.name] = def.initial
        }
        return RenderStateStore(initial: initial)
    }
}

// MARK: - EventHandlerRegistry

/// A registry of event handler callbacks that the host app provides.
///
/// The IR references events by string (e.g. `"navigate('detail')"`). The registry
/// maps those strings to Swift closures.
public final class EventHandlerRegistry: @unchecked Sendable {
    public typealias Handler = @Sendable ([IRValue]) -> Void

    private var handlers: [String: Handler]
    private let lock = NSLock()

    /// A catch-all handler for events that don't have a specific registration.
    public var catchAll: Handler?

    public init(handlers: [String: Handler] = [:]) {
        self.handlers = handlers
    }

    /// Registers a handler for an event name.
    public func register(_ event: String, handler: @escaping Handler) {
        lock.lock()
        defer { lock.unlock() }
        handlers[event] = handler
    }

    /// Fires an event by name with optional arguments.
    public func fire(_ event: String, args: [IRValue] = []) {
        lock.lock()
        let handler = handlers[event]
        lock.unlock()

        if let handler = handler {
            handler(args)
        } else {
            catchAll?(args)
        }
    }

    /// Returns all registered event names.
    public var registeredEvents: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(handlers.keys)
    }
}
