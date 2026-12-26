#if canImport(SwiftUI)
import SwiftUI
import Foundation

/// The main entry point for rendering FlexKit JSON IR as SwiftUI views.
///
/// `FlexRenderer` parses JSON IR, manages component state, and produces SwiftUI
/// views that react to state changes.
///
/// Usage:
/// ```swift
/// let renderer = FlexRenderer()
/// let view = try renderer.render(ir: jsonString)
/// ```
public final class FlexRenderer: @unchecked Sendable {
    /// The current IR being rendered.
    private var currentIR: FlexKitIR?

    /// The render context for the current component.
    private var context: RenderContext?

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// Callback invoked when state changes (used to trigger SwiftUI re-renders).
    public var onStateChange: (@Sendable (String, IRValue) -> Void)?

    public init() {}

    /// Renders a JSON IR string into a SwiftUI `AnyView`.
    ///
    /// - Parameter ir: The JSON IR string produced by the FlexKit compiler.
    /// - Returns: An `AnyView` representing the rendered component.
    /// - Throws: `IRParserError` if the JSON is invalid.
    public func render(ir json: String) throws -> AnyView {
        let parsed = try IRParser.parse(json: json)
        return try render(ir: parsed)
    }

    /// Renders a `FlexKitIR` into a SwiftUI `AnyView`.
    ///
    /// - Parameter ir: The parsed IR to render.
    /// - Returns: An `AnyView` representing the rendered component.
    public func render(ir: FlexKitIR) throws -> AnyView {
        lock.lock()
        defer { lock.unlock() }

        currentIR = ir

        // Initialize state from IR definitions
        let stateStore = RenderStateStore.fromDefinitions(ir.state)

        // Build the render context
        let ctx = RenderContext(
            props: [:],
            state: stateStore,
            styles: ir.styles,
            bindings: ir.bindings,
            eventHandlers: EventHandlerRegistry()
        )
        context = ctx

        // Build the view tree
        return FlexViewBuilder.build(node: ir.root, context: ctx)
    }

    /// Renders a JSON IR string with initial props.
    ///
    /// - Parameters:
    ///   - json: The JSON IR string.
    ///   - props: Initial props to pass to the component.
    /// - Returns: An `AnyView` representing the rendered component.
    public func render(json: String, props: [String: IRValue]) throws -> AnyView {
        let parsed = try IRParser.parse(json: json)
        return try render(ir: parsed, props: props)
    }

    /// Renders a `FlexKitIR` with initial props.
    public func render(ir: FlexKitIR, props: [String: IRValue]) throws -> AnyView {
        lock.lock()
        defer { lock.unlock() }

        currentIR = ir

        let stateStore = RenderStateStore.fromDefinitions(ir.state)

        let ctx = RenderContext(
            props: props,
            state: stateStore,
            styles: ir.styles,
            bindings: ir.bindings,
            eventHandlers: EventHandlerRegistry()
        )
        context = ctx

        return FlexViewBuilder.build(node: ir.root, context: ctx)
    }

    /// Updates the state and re-renders the view.
    ///
    /// - Parameters:
    ///   - state: The new state values to merge.
    /// - Returns: An `AnyView` representing the re-rendered component.
    public func update(state: [String: IRValue]) -> AnyView? {
        lock.lock()
        defer { lock.unlock() }

        guard let ir = currentIR, let ctx = context else { return nil }

        // Update state
        for (key, value) in state {
            ctx.state.set(key, value: value)
        }

        // Re-render
        return FlexViewBuilder.build(node: ir.root, context: ctx)
    }

    /// Updates the props and re-renders the view.
    ///
    /// - Parameters:
    ///   - props: The new props to merge.
    /// - Returns: An `AnyView` representing the re-rendered component.
    public func update(props: [String: IRValue]) -> AnyView? {
        lock.lock()
        defer { lock.unlock() }

        guard let ir = currentIR, let ctx = context else { return nil }

        // Build new context with updated props
        let newCtx = RenderContext(
            props: ctx.props.merging(props) { _, new in new },
            state: ctx.state,
            styles: ctx.styles,
            bindings: ctx.bindings,
            eventHandlers: ctx.eventHandlers,
            parent: ctx.parent,
            loopVars: ctx.loopVars
        )
        context = newCtx

        return FlexViewBuilder.build(node: ir.root, context: newCtx)
    }

    /// Registers an event handler.
    ///
    /// - Parameters:
    ///   - event: The event name (e.g. "navigate('detail')").
    ///   - handler: The handler closure.
    public func registerEventHandler(_ event: String, handler: @escaping @Sendable ([IRValue]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        context?.eventHandlers.register(event, handler: handler)
    }

    /// Gets the current state snapshot.
    public var stateSnapshot: [String: IRValue] {
        lock.lock()
        defer { lock.unlock() }
        return context?.state.snapshot() ?? [:]
    }

    /// Gets the current IR.
    public var currentIRSnapshot: FlexKitIR? {
        lock.lock()
        defer { lock.unlock() }
        return currentIR
    }
}

// MARK: - SwiftUI View Wrapper

/// A SwiftUI view that wraps a `FlexRenderer` and re-renders on state changes.
///
/// Usage:
/// ```swift
/// struct MyComponent: View {
///     var body: some View {
///         FlexKitView(ir: jsonString)
///     }
/// }
/// ```
@available(iOS 16.0, macOS 13.0, *)
public struct FlexKitView: View {
    private let ir: FlexKitIR
    private let props: [String: IRValue]
    @StateObject private var viewModel: FlexKitViewModel

    public init(ir: FlexKitIR, props: [String: IRValue] = [:]) {
        self.ir = ir
        self.props = props
        _viewModel = StateObject(wrappedValue: FlexKitViewModel(ir: ir, props: props))
    }

    public init(json: String, props: [String: IRValue] = [:]) throws {
        let parsed = try IRParser.parse(json: json)
        self.ir = parsed
        self.props = props
        _viewModel = StateObject(wrappedValue: FlexKitViewModel(ir: parsed, props: props))
    }

    public var body: some View {
        viewModel.renderedView
    }
}

/// Observable view model that drives re-renders.
@available(iOS 16.0, macOS 13.0, *)
public final class FlexKitViewModel: ObservableObject {
    @Published var renderedView: AnyView
    private let renderer: FlexRenderer
    private let ir: FlexKitIR

    init(ir: FlexKitIR, props: [String: IRValue]) {
        self.ir = ir
        self.renderer = FlexRenderer()
        self.renderedView = (try? renderer.render(ir: ir, props: props)) ?? AnyView(EmptyView())
        self.renderer.onStateChange = { [weak self] _, _ in
            DispatchQueue.main.async {
                if let newView = self?.renderer.update(state: [:]) {
                    self?.renderedView = newView
                }
            }
        }
    }

    /// Updates state and triggers a re-render.
    public func updateState(_ state: [String: IRValue]) {
        if let newView = renderer.update(state: state) {
            renderedView = newView
        }
    }
}

#endif
