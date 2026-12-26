import Foundation
import JavaScriptCore
import FlexRuntime
import FlexRenderer

#if canImport(SwiftUI)
import SwiftUI
#endif

/// Bridge API for rendering FlexKit JSON IR and JS Bundles.
///
/// `RenderBridge` connects the FlexRuntime (JavaScriptCore) with the FlexRenderer
/// (SwiftUI), allowing JavaScript code to trigger native rendering.
///
/// TypeScript interface:
/// ```typescript
/// interface RenderAPI {
///   renderJSON(ir: string): void;
///   renderJS(bundle: string): void;
///   updateState(componentId: string, state: object): void;
///   callEffect(effectId: string, args: any[]): void;
/// }
/// ```
public final class RenderBridge: @unchecked Sendable {
    /// The FlexRenderer instance.
    private let renderer: FlexRenderer

    /// The FlexRuntime instance.
    private weak var runtime: FlexRuntime?

    /// Handler for render events — called when JS triggers a render.
    public var renderHandler: ((AnyView) -> Void)?

    /// Handler for state update events.
    public var stateUpdateHandler: ((String, [String: IRValue]) -> Void)?

    /// Creates a new RenderBridge.
    public init(renderer: FlexRenderer = FlexRenderer()) {
        self.renderer = renderer
    }

    /// Renders a JSON IR string and returns the SwiftUI view.
    ///
    /// - Parameter ir: The JSON IR string.
    /// - Returns: The rendered `AnyView`.
    /// - Throws: `IRParserError` if the JSON is invalid.
    public func renderJSON(ir: String) throws -> AnyView {
        let view = try renderer.render(ir: ir)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.renderHandler?(view)
        }
        return view
    }

    /// Renders a JS Bundle by evaluating it in the FlexRuntime.
    ///
    /// The JS bundle is expected to call `FlexKit.Render.renderJSON(ir)` or
    /// `FlexKit.Render.renderJS(component)` to trigger rendering.
    ///
    /// - Parameter bundle: The JavaScript bundle string.
    /// - Throws: `FlexRuntimeError` if evaluation fails.
    public func renderJS(bundle: String) throws {
        guard let runtime = runtime else {
            throw FlexRuntimeError.notStarted
        }
        _ = try runtime.evaluate(script: bundle)
    }

    /// Updates the state of a rendered component.
    ///
    /// - Parameters:
    ///   - componentId: The component identifier (currently unused; reserved for multi-component support).
    ///   - state: The new state values.
    public func updateState(componentId: String, state: [String: IRValue]) {
        let _ = renderer.update(state: state)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.stateUpdateHandler?(componentId, state)
        }
    }

    /// Calls an effect by ID.
    ///
    /// - Parameters:
    ///   - effectId: The effect identifier.
    ///   - args: The arguments to pass to the effect handler.
    public func callEffect(effectId: String, args: [IRValue] = []) {
        renderer.registerEventHandler(effectId) { _ in
            // Effect is fired
        }
    }

    /// Registers the render bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        self.runtime = runtime

        // FlexKit.Render.renderJSON(ir)
        runtime.register(at: "FlexKit.Render.renderJSON") { [weak self] args in
            guard let self = self, let args = args, let jsonArg = args.first as? String else {
                return nil
            }
            do {
                _ = try self.renderJSON(ir: jsonArg)
            } catch {
                print("[RenderBridge] renderJSON failed: \(error)")
            }
            return nil
        }

        // FlexKit.Render.renderJS(bundle)
        runtime.register(at: "FlexKit.Render.renderJS") { [weak self] args in
            guard let self = self, let args = args, let bundle = args.first as? String else {
                return nil
            }
            do {
                try self.renderJS(bundle: bundle)
            } catch {
                print("[RenderBridge] renderJS failed: \(error)")
            }
            return nil
        }

        // FlexKit.Render.updateState(componentId, state)
        runtime.register(at: "FlexKit.Render.updateState") { [weak self] args in
            guard let self = self, let args = args, args.count >= 2 else { return nil }
            let componentId = args[0] as? String ?? ""
            let stateDict = args[1] as? [String: Any] ?? [:]
            let irState = stateDict.mapValues { IRValue.from($0) }
            self.updateState(componentId: componentId, state: irState)
            return nil
        }

        // FlexKit.Render.callEffect(effectId, args)
        runtime.register(at: "FlexKit.Render.callEffect") { [weak self] args in
            guard let self = self, let args = args, let effectId = args.first as? String else {
                return nil
            }
            let irArgs = args.dropFirst().map { IRValue.from($0) }
            self.callEffect(effectId: effectId, args: irArgs)
            return nil
        }
    }
}

// MARK: - IRValue bridging

extension IRValue {
    /// Creates an IRValue from an arbitrary Any value (typically from JSValue bridging).
    public static func from(_ value: Any) -> IRValue {
        switch value {
        case is NSNull:
            return .null
        case let bool as Bool:
            return .bool(bool)
        case let int as Int:
            return .int(int)
        case let double as Double:
            return .double(double)
        case let string as String:
            return .string(string)
        case let array as [Any]:
            return .array(array.map { IRValue.from($0) })
        case let dict as [String: Any]:
            return .object(dict.mapValues { IRValue.from($0) })
        default:
            return .null
        }
    }
}
