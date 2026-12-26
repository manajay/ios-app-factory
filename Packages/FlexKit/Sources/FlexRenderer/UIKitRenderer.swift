#if canImport(UIKit)
import UIKit
import Foundation

/// Renders FlexKit JSON IR into UIKit view hierarchies.
///
/// This is the UIKit counterpart of the SwiftUI-based `FlexRenderer`.
/// It parses JSON IR, builds a `RenderContext`, and produces a `UIView` tree
/// using Auto Layout.
///
/// Usage:
/// ```swift
/// let renderer = UIKitRenderer()
/// let view = try renderer.renderToUIView(ir: jsonString)
/// ```
public final class UIKitRenderer: @unchecked Sendable {
    /// The current IR being rendered.
    private var currentIR: FlexKitIR?

    /// The render context for the current component.
    private var context: RenderContext?

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The root view produced by the last render (for state updates).
    private weak var rootView: UIView?

    public init() {}

    /// Renders a JSON IR string into a UIKit view hierarchy.
    ///
    /// - Parameter ir: The JSON IR string.
    /// - Returns: A `UIView` representing the rendered component.
    /// - Throws: `IRParserError` if the JSON is invalid.
    public func renderToUIView(ir json: String) throws -> UIView {
        let parsed = try IRParser.parse(json: json)
        return try renderToUIView(ir: parsed)
    }

    /// Renders a parsed `FlexKitIR` into a UIKit view hierarchy.
    ///
    /// - Parameter ir: The parsed IR.
    /// - Returns: A `UIView` representing the rendered component.
    public func renderToUIView(ir: FlexKitIR) throws -> UIView {
        lock.lock()
        defer { lock.unlock() }

        currentIR = ir

        let stateStore = RenderStateStore.fromDefinitions(ir.state)
        let ctx = RenderContext(
            props: [:],
            state: stateStore,
            styles: ir.styles,
            bindings: ir.bindings,
            eventHandlers: EventHandlerRegistry()
        )
        context = ctx

        let view = UIKitViewBuilder.build(node: ir.root, context: ctx)
        rootView = view
        return view
    }

    /// Updates state values and refreshes the rendered view.
    ///
    /// - Parameters:
    ///   - state: A dictionary of state key-value pairs to update.
    ///   - view: The root view returned by a previous `renderToUIView` call.
    public func update(state: [String: Any], in view: UIView) {
        lock.lock()
        defer { lock.unlock() }

        guard let ctx = context, let ir = currentIR else { return }

        for (key, value) in state {
            let irValue = UIKitRenderer.anyToIRValue(value)
            ctx.state.set(key, value: irValue)
        }

        // Rebuild the view hierarchy in-place
        let parent = view.superview
        let constraints = view.constraints
        let frame = view.frame

        // Remove old subviews
        view.subviews.forEach { $0.removeFromSuperview() }

        // Rebuild
        let newContent = UIKitViewBuilder.build(node: ir.root, context: ctx)
        for sub in newContent.subviews {
            view.addSubview(sub)
        }

        // Re-apply frame if no auto-layout
        if !view.translatesAutoresizingMaskIntoConstraints {
            // Constraints are on the parent; we just rebuild children
        } else {
            view.frame = frame
        }
    }

    /// Converts an `Any` value to an `IRValue`.
    static func anyToIRValue(_ value: Any) -> IRValue {
        if value is NSNull { return .null }
        if let b = value as? Bool { return .bool(b) }
        if let i = value as? Int { return .int(i) }
        if let d = value as? Double { return .double(d) }
        if let s = value as? String { return .string(s) }
        if let arr = value as? [Any] { return .array(arr.map { anyToIRValue($0) }) }
        if let dict = value as? [String: Any] {
            return .object(dict.mapValues { anyToIRValue($0) })
        }
        return .string("\(value)")
    }
}

// MARK: - UIKitViewBuilder

/// Builds UIKit view hierarchies from `NodeDescriptor` IR nodes.
public struct UIKitViewBuilder {
    /// Builds a UIView from a node descriptor.
    public static func build(node: NodeDescriptor, context: RenderContext) -> UIView {
        // Evaluate condition
        if let condition = node.condition {
            if !evaluateCondition(condition, context: context) {
                return UIView()
            }
        }

        switch node.type {
        case "View":       return buildContainer(node: node, context: context)
        case "Text":       return buildText(node: node, context: context)
        case "Button":     return buildButton(node: node, context: context)
        case "Image":      return buildImage(node: node, context: context)
        case "ScrollView": return buildScrollView(node: node, context: context)
        default:           return buildContainer(node: node, context: context)
        }
    }

    // MARK: - Container (View)

    private static func buildContainer(node: NodeDescriptor, context: RenderContext) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        applyStyles(container, props: node.props, context: context)

        // Determine layout direction
        let direction = node.props["direction"]?.stringValue ?? node.props["axis"]?.stringValue ?? "vertical"
        let spacing = node.props["spacing"]?.doubleValue ?? 8

        var previousView: UIView?
        for child in node.children {
            let childView: UIView
            switch child {
            case .node(let n):
                childView = build(node: n, context: context)
            case .text(let t):
                let resolved = resolveTemplateString(t, context: context)
                let label = UILabel()
                label.text = resolved
                label.translatesAutoresizingMaskIntoConstraints = false
                childView = label
            }
            container.addSubview(childView)

            // Auto Layout
            switch direction {
            case "horizontal":
                childView.topAnchor.constraint(equalTo: container.topAnchor).isActive = true
                childView.bottomAnchor.constraint(equalTo: container.bottomAnchor).isActive = true
                if let prev = previousView {
                    childView.leadingAnchor.constraint(equalTo: prev.trailingAnchor, constant: spacing).isActive = true
                } else {
                    childView.leadingAnchor.constraint(equalTo: container.leadingAnchor).isActive = true
                }
            default: // vertical
                childView.leadingAnchor.constraint(equalTo: container.leadingAnchor).isActive = true
                childView.trailingAnchor.constraint(equalTo: container.trailingAnchor).isActive = true
                if let prev = previousView {
                    childView.topAnchor.constraint(equalTo: prev.bottomAnchor, constant: spacing).isActive = true
                } else {
                    childView.topAnchor.constraint(equalTo: container.topAnchor).isActive = true
                }
            }
            previousView = childView
        }

        // Last child pins to trailing/bottom
        if let last = previousView {
            switch direction {
            case "horizontal":
                last.trailingAnchor.constraint(equalTo: container.trailingAnchor).isActive = true
            default:
                last.bottomAnchor.constraint(equalTo: container.bottomAnchor).isActive = true
            }
        }

        return container
    }

    // MARK: - Text

    private static func buildText(node: NodeDescriptor, context: RenderContext) -> UIView {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0

        let text = resolveTextContent(node.children, context: context)
        label.text = text

        if let fontSize = node.props["fontSize"]?.doubleValue {
            label.font = UIFont.systemFont(ofSize: CGFloat(fontSize))
        }
        if let fontWeight = node.props["fontWeight"]?.stringValue {
            let size = node.props["fontSize"]?.doubleValue ?? 17
            switch fontWeight {
            case "bold": label.font = .systemFont(ofSize: CGFloat(size), weight: .bold)
            case "semibold": label.font = .systemFont(ofSize: CGFloat(size), weight: .semibold)
            case "medium": label.font = .systemFont(ofSize: CGFloat(size), weight: .medium)
            case "light": label.font = .systemFont(ofSize: CGFloat(size), weight: .light)
            default: break
            }
        }
        if let color = node.props["color"]?.stringValue {
            label.textColor = parseUIColor(color)
        }

        applyStyles(label, props: node.props, context: context)
        return label
    }

    // MARK: - Button

    private static func buildButton(node: NodeDescriptor, context: RenderContext) -> UIView {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false

        let title = node.props["title"]?.stringValue ?? resolveTextContent(node.children, context: context)
        button.setTitle(title, for: .normal)

        if let color = node.props["color"]?.stringValue {
            button.setTitleColor(parseUIColor(color), for: .normal)
        }

        if let onPress = node.props["onPress"]?.stringValue {
            button.addAction(UIAction { _ in
                context.eventHandlers.fire(onPress)
            }, for: .touchUpInside)
        }

        applyStyles(button, props: node.props, context: context)
        return button
    }

    // MARK: - Image

    private static func buildImage(node: NodeDescriptor, context: RenderContext) -> UIView {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit

        if let systemName = node.props["systemName"]?.stringValue {
            imageView.image = UIImage(systemName: systemName)
        }
        if let tint = node.props["tintColor"]?.stringValue {
            imageView.tintColor = parseUIColor(tint)
        }

        applyStyles(imageView, props: node.props, context: context)
        return imageView
    }

    // MARK: - ScrollView

    private static func buildScrollView(node: NodeDescriptor, context: RenderContext) -> UIView {
        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let content = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])

        let direction = node.props["direction"]?.stringValue ?? "vertical"
        var previousView: UIView?
        for child in node.children {
            let childView: UIView
            switch child {
            case .node(let n): childView = build(node: n, context: context)
            case .text(let t):
                let label = UILabel()
                label.text = resolveTemplateString(t, context: context)
                label.translatesAutoresizingMaskIntoConstraints = false
                label.numberOfLines = 0
                childView = label
            }
            content.addSubview(childView)

            childView.leadingAnchor.constraint(equalTo: content.leadingAnchor).isActive = true
            childView.trailingAnchor.constraint(equalTo: content.trailingAnchor).isActive = true

            if let prev = previousView {
                childView.topAnchor.constraint(equalTo: prev.bottomAnchor, constant: 8).isActive = true
            } else {
                childView.topAnchor.constraint(equalTo: content.topAnchor).isActive = true
            }
            previousView = childView
        }
        if let last = previousView {
            last.bottomAnchor.constraint(equalTo: content.bottomAnchor).isActive = true
        }

        applyStyles(scrollView, props: node.props, context: context)
        return scrollView
    }

    // MARK: - Style application

    private static func applyStyles(_ view: UIView, props: [String: IRValue], context: RenderContext) {
        if let padding = props["padding"]?.doubleValue {
            // Padding is applied via child constraints in containers;
            // for leaf views we use layoutMargins
            view.layoutMargins = UIEdgeInsets(
                top: CGFloat(padding), left: CGFloat(padding),
                bottom: CGFloat(padding), right: CGFloat(padding)
            )
        }
        if let bgColor = props["backgroundColor"]?.stringValue
            ?? resolvedStyleString(props, context: context, key: "backgroundColor") {
            view.backgroundColor = parseUIColor(bgColor)
        }
        if let cr = props["cornerRadius"]?.doubleValue
            ?? resolvedStyleDouble(props, context: context, key: "borderRadius") {
            view.layer.cornerRadius = CGFloat(cr)
            view.layer.masksToBounds = true
        }
        if let width = props["width"]?.doubleValue {
            view.widthAnchor.constraint(equalToConstant: CGFloat(width)).isActive = true
        }
        if let height = props["height"]?.doubleValue {
            view.heightAnchor.constraint(equalToConstant: CGFloat(height)).isActive = true
        }
        if let opacity = props["opacity"]?.doubleValue {
            view.alpha = CGFloat(opacity)
        }
    }

    // MARK: - Template resolution

    private static func resolveTemplateString(_ template: String, context: RenderContext) -> String {
        var result = template
        guard let regex = try? NSRegularExpression(pattern: "\\{\\{(.*?)\\}\\}") else { return template }
        let matches = regex.matches(in: template, range: NSRange(template.startIndex..., in: template))
        for match in matches.reversed() {
            guard let fullRange = Range(match.range, in: result),
                  let exprRange = Range(match.range(at: 1), in: result) else { continue }
            let expr = String(result[exprRange]).trimmingCharacters(in: .whitespaces)
            result.replaceSubrange(fullRange, with: resolveExpressionString(expr, context: context))
        }
        return result
    }

    private static func resolveExpressionString(_ expr: String, context: RenderContext) -> String {
        let parts = expr.split(separator: ".").map(String.init)
        switch parts.first {
        case "state":
            if parts.count >= 2, let v = context.state.get(parts[1]) { return irValueToString(v) }
        case "props":
            if parts.count >= 2, let v = context.props[parts[1]] { return irValueToString(v) }
        default:
            if let v = context.resolve(expr) { return irValueToString(v) }
        }
        return "{{\(expr)}}"
    }

    private static func irValueToString(_ v: IRValue) -> String {
        switch v {
        case .null: return ""
        case .bool(let b): return b ? "true" : "false"
        case .int(let i): return "\(i)"
        case .double(let d): return "\(d)"
        case .string(let s): return s
        case .array: return "[Array]"
        case .object: return "[Object]"
        }
    }

    private static func resolveTextContent(_ children: [IRChild], context: RenderContext) -> String {
        children.map { child -> String in
            switch child {
            case .text(let t): return resolveTemplateString(t, context: context)
            case .node: return ""
            }
        }.joined()
    }

    private static func resolvedStyleString(_ props: [String: IRValue], context: RenderContext, key: String) -> String? {
        guard let ref = props["style"]?.stringValue ?? props["styleName"]?.stringValue else { return nil }
        return context.styles[ref]?[key]?.stringValue
    }

    private static func resolvedStyleDouble(_ props: [String: IRValue], context: RenderContext, key: String) -> Double? {
        guard let ref = props["style"]?.stringValue ?? props["styleName"]?.stringValue else { return nil }
        return context.styles[ref]?[key]?.doubleValue
    }

    private static func evaluateCondition(_ expr: Expression, context: RenderContext) -> Bool {
        let value = expr.value
        switch value {
        case .bool(let b): return b
        case .int(let i): return i != 0
        case .double(let d): return d != 0
        case .string(let s): return !s.isEmpty
        case .null: return false
        default: return true
        }
    }
}

// MARK: - UIColor Parsing

/// Parses a hex color string into a UIColor.
public func parseUIColor(_ hex: String) -> UIColor {
    var h = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
    var rgb: UInt64 = 0
    Scanner(string: h).scanHexInt64(&rgb)
    let r, g, b: CGFloat
    if h.count == 3 {
        r = CGFloat((rgb & 0xF00) >> 8) / 15.0
        g = CGFloat((rgb & 0x0F0) >> 4) / 15.0
        b = CGFloat(rgb & 0x00F) / 15.0
    } else {
        r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        b = CGFloat(rgb & 0x0000FF) / 255.0
    }
    return UIColor(red: r, green: g, blue: b, alpha: 1.0)
}

#endif
