#if canImport(SwiftUI)
import SwiftUI
import Foundation

/// Builds SwiftUI views from `NodeDescriptor` IR nodes.
public struct FlexViewBuilder: Sendable {
    public init() {}

    /// Builds a SwiftUI view from a node descriptor.
    public static func build(node: NodeDescriptor, context: RenderContext) -> AnyView {
        if let condition = node.condition {
            if !evaluateCondition(condition, context: context) {
                return AnyView(EmptyView())
            }
        }
        if let loop = node.loop {
            return buildLoop(node: node, loop: loop, context: context)
        }
        switch node.type {
        case "View":       return buildContainer(node: node, context: context)
        case "Text":       return buildText(node: node, context: context)
        case "Button":     return buildButton(node: node, context: context)
        case "Image":      return buildImage(node: node, context: context)
        case "TextInput":  return buildTextInput(node: node, context: context)
        case "ScrollView": return buildScrollView(node: node, context: context)
        case "ListView":   return buildListView(node: node, context: context)
        case "Switch", "CheckBox": return buildToggle(node: node, context: context)
        case "Slider":     return buildSlider(node: node, context: context)
        case "Modal":      return buildModal(node: node, context: context)
        case "Toast":      return buildToast(node: node, context: context)
        case "Alert":      return buildAlert(node: node, context: context)
        default:           return buildContainer(node: node, context: context)
        }
    }

    // MARK: - Helpers to resolve children into [AnyView]

    private static func resolveChildren(_ children: [IRChild], context: RenderContext) -> [AnyView] {
        children.map { child -> AnyView in
            switch child {
            case .text(let t): return AnyView(Text(resolveTemplateString(t, context: context)))
            case .node(let n): return build(node: n, context: context)
            }
        }
    }

    // MARK: - Container

    private static func buildContainer(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let direction = node.props["direction"]?.stringValue ?? node.props["axis"]?.stringValue
        let childViews = resolveChildren(node.children, context: context)
        let sp = node.props["spacing"]?.doubleValue.map { CGFloat($0) } ?? 8

        let styled: AnyView
        switch direction {
        case "horizontal":
            styled = AnyView(HStack(spacing: sp) {
                ForEach(childViews.indices, id: \.self) { childViews[$0] }
            })
        case "overlay", "zstack":
            styled = AnyView(ZStack {
                ForEach(childViews.indices, id: \.self) { childViews[$0] }
            })
        default:
            styled = AnyView(VStack(spacing: sp) {
                ForEach(childViews.indices, id: \.self) { childViews[$0] }
            })
        }
        return applyStyle(styled, props: node.props, context: context)
    }

    // MARK: - Text

    private static func buildText(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let text = resolveTextContent(node.children, context: context)
        let fontSize = node.props["fontSize"]?.doubleValue
            ?? resolvedStyleDouble(node.props, context: context, key: "fontSize")
        let fontWeight = node.props["fontWeight"]?.stringValue
            ?? resolvedStyleString(node.props, context: context, key: "fontWeight")

        var textView: AnyView
        if let size = fontSize {
            textView = AnyView(Text(text).font(.system(size: size, weight: parseFontWeight(fontWeight))))
        } else if let weight = fontWeight {
            textView = AnyView(Text(text).font(.system(size: 17, weight: parseFontWeight(weight))))
        } else {
            textView = AnyView(Text(text))
        }

        if let color = node.props["color"]?.stringValue
            ?? resolvedStyleString(node.props, context: context, key: "color") {
            textView = AnyView(textView.foregroundColor(parseSwiftUIColor(color)))
        }

        if let alignment = node.props["alignment"]?.stringValue {
            switch alignment {
            case "center":          textView = AnyView(textView.multilineTextAlignment(.center))
            case "right", "trailing": textView = AnyView(textView.multilineTextAlignment(.trailing))
            case "left", "leading":   textView = AnyView(textView.multilineTextAlignment(.leading))
            default: break
            }
        }

        return applyStyle(textView, props: node.props, context: context)
    }

    // MARK: - Button

    private static func buildButton(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let title = node.props["title"]?.stringValue ?? resolveTextContent(node.children, context: context)
        let button = Button(title) {
            if let onPress = node.props["onPress"]?.stringValue {
                context.eventHandlers.fire(onPress)
            }
        }
        return applyStyle(AnyView(button), props: node.props, context: context)
    }

    // MARK: - Image

    private static func buildImage(node: NodeDescriptor, context: RenderContext) -> AnyView {
        if let url = node.props["url"]?.stringValue ?? node.props["src"]?.stringValue,
           let resolvedURL = URL(string: url) {
            let asyncImage = AsyncImage(url: resolvedURL) { phase in
                switch phase {
                case .empty: ProgressView()
                case .success(let image): image.resizable()
                case .failure: Image(systemName: "photo")
                @unknown default: EmptyView()
                }
            }
            return applyStyle(AnyView(asyncImage), props: node.props, context: context)
        }
        if let systemName = node.props["systemName"]?.stringValue {
            return applyStyle(AnyView(Image(systemName: systemName)), props: node.props, context: context)
        }
        if let name = node.props["name"]?.stringValue ?? node.props["imageName"]?.stringValue {
            return applyStyle(AnyView(Image(name)), props: node.props, context: context)
        }
        return AnyView(EmptyView())
    }

    // MARK: - TextInput

    private static func buildTextInput(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let placeholder = node.props["placeholder"]?.stringValue ?? ""
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue

        if let stateKey = stateKey {
            let binding = SwiftUI.Binding<String>(
                get: { context.state.get(stateKey)?.stringValue ?? "" },
                set: { newValue in
                    context.state.set(stateKey, value: .string(newValue))
                    if let onChange = node.props["onChange"]?.stringValue {
                        context.eventHandlers.fire(onChange, args: [.string(newValue)])
                    }
                }
            )
            return applyStyle(AnyView(TextField(placeholder, text: binding)), props: node.props, context: context)
        }
        return applyStyle(AnyView(TextField(placeholder, text: .constant(""))), props: node.props, context: context)
    }

    // MARK: - ScrollView

    private static func buildScrollView(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let axis: Axis.Set = node.props["direction"]?.stringValue == "horizontal" ? .horizontal : .vertical
        let childViews = resolveChildren(node.children, context: context)
        let sv = ScrollView(axis) {
            ForEach(childViews.indices, id: \.self) { childViews[$0] }
        }
        return applyStyle(AnyView(sv), props: node.props, context: context)
    }

    // MARK: - ListView

    private static func buildListView(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let childViews = resolveChildren(node.children, context: context)
        let lv = ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(childViews.indices, id: \.self) { childViews[$0] }
            }
        }
        return applyStyle(AnyView(lv), props: node.props, context: context)
    }

    // MARK: - Toggle

    private static func buildToggle(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let label = node.props["label"]?.stringValue ?? resolveTextContent(node.children, context: context)
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue

        if let stateKey = stateKey {
            let binding = SwiftUI.Binding<Bool>(
                get: { context.state.get(stateKey)?.boolValue ?? false },
                set: { newValue in
                    context.state.set(stateKey, value: .bool(newValue))
                    if let onChange = node.props["onChange"]?.stringValue {
                        context.eventHandlers.fire(onChange, args: [.bool(newValue)])
                    }
                }
            )
            return applyStyle(AnyView(Toggle(label, isOn: binding)), props: node.props, context: context)
        }
        return AnyView(Toggle(label, isOn: .constant(false)))
    }

    // MARK: - Slider

    private static func buildSlider(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue
        let minVal = node.props["min"]?.doubleValue ?? 0
        let maxVal = node.props["max"]?.doubleValue ?? 1

        if let stateKey = stateKey {
            let binding = SwiftUI.Binding<Double>(
                get: { context.state.get(stateKey)?.doubleValue ?? minVal },
                set: { newValue in
                    context.state.set(stateKey, value: .double(newValue))
                    if let onChange = node.props["onChange"]?.stringValue {
                        context.eventHandlers.fire(onChange, args: [.double(newValue)])
                    }
                }
            )
            if let step = node.props["step"]?.doubleValue {
                return applyStyle(AnyView(Slider(value: binding, in: minVal...maxVal, step: step)), props: node.props, context: context)
            }
            return applyStyle(AnyView(Slider(value: binding, in: minVal...maxVal)), props: node.props, context: context)
        }
        return AnyView(Slider(value: .constant(minVal), in: minVal...maxVal))
    }

    // MARK: - Modal

    private static func buildModal(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue
        let isPresented: SwiftUI.Binding<Bool>
        if let stateKey = stateKey {
            isPresented = SwiftUI.Binding<Bool>(
                get: { context.state.get(stateKey)?.boolValue ?? false },
                set: { newValue in context.state.set(stateKey, value: .bool(newValue)) }
            )
        } else {
            isPresented = .constant(true)
        }
        let childViews = resolveChildren(node.children, context: context)
        return AnyView(Color.clear.sheet(isPresented: isPresented) {
            ForEach(childViews.indices, id: \.self) { childViews[$0] }
        })
    }

    // MARK: - Toast

    private static func buildToast(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let message = node.props["message"]?.stringValue ?? resolveTextContent(node.children, context: context)
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue
        let isShowing: SwiftUI.Binding<Bool>
        if let stateKey = stateKey {
            isShowing = SwiftUI.Binding<Bool>(
                get: { context.state.get(stateKey)?.boolValue ?? false },
                set: { newValue in context.state.set(stateKey, value: .bool(newValue)) }
            )
        } else {
            isShowing = .constant(false)
        }
        return AnyView(Color.clear.overlay(
            Group {
                if isShowing.wrappedValue {
                    Text(message)
                        .padding().background(Color.black.opacity(0.7))
                        .foregroundColor(.white).cornerRadius(10)
                        .padding(.bottom, 50)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
        ))
    }

    // MARK: - Alert

    private static func buildAlert(node: NodeDescriptor, context: RenderContext) -> AnyView {
        let title = node.props["title"]?.stringValue ?? ""
        let message = node.props["message"]?.stringValue ?? ""
        let stateKey = node.props["bindState"]?.stringValue ?? node.props["state"]?.stringValue
        let isPresented: SwiftUI.Binding<Bool>
        if let stateKey = stateKey {
            isPresented = SwiftUI.Binding<Bool>(
                get: { context.state.get(stateKey)?.boolValue ?? false },
                set: { newValue in context.state.set(stateKey, value: .bool(newValue)) }
            )
        } else {
            isPresented = .constant(false)
        }
        return AnyView(Color.clear.alert(title, isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        })
    }

    // MARK: - Loop

    private static func buildLoop(node: NodeDescriptor, loop: LoopDescriptor, context: RenderContext) -> AnyView {
        let items = evaluateExpression(loop.source, context: context)
        guard let array = items.arrayValue else { return AnyView(EmptyView()) }

        let looplessNode = NodeDescriptor(
            type: node.type, props: node.props, children: node.children,
            condition: node.condition, loop: nil
        )
        let childViews = array.enumerated().map { index, item -> AnyView in
            let childContext = context.loopContext(item: item, index: index, itemName: loop.item, indexName: loop.index)
            return build(node: looplessNode, context: childContext)
        }
        return AnyView(ForEach(childViews.indices, id: \.self) { childViews[$0] })
    }

    // MARK: - Style

    private static func applyStyle(_ view: AnyView, props: [String: IRValue], context: RenderContext) -> AnyView {
        var result = view
        if let padding = props["padding"]?.doubleValue {
            result = AnyView(result.padding(padding))
        }
        if let bgColor = props["backgroundColor"]?.stringValue
            ?? resolvedStyleString(props, context: context, key: "backgroundColor") {
            result = AnyView(result.background(parseSwiftUIColor(bgColor)))
        }
        if let cr = props["cornerRadius"]?.doubleValue
            ?? resolvedStyleDouble(props, context: context, key: "borderRadius") {
            result = AnyView(result.cornerRadius(cr))
        }
        if let opacity = props["opacity"]?.doubleValue {
            result = AnyView(result.opacity(opacity))
        }
        let width = props["width"]?.doubleValue ?? resolvedStyleDouble(props, context: context, key: "width")
        let height = props["height"]?.doubleValue ?? resolvedStyleDouble(props, context: context, key: "height")
        if width != nil || height != nil {
            result = AnyView(result.frame(width: width.map { CGFloat($0) }, height: height.map { CGFloat($0) }))
        }
        return result
    }

    // MARK: - Expressions

    static func evaluateCondition(_ expr: Expression, context: RenderContext) -> Bool {
        let value = evaluateExpression(expr, context: context)
        switch value {
        case .bool(let b): return b
        case .int(let i): return i != 0
        case .double(let d): return d != 0
        case .string(let s): return !s.isEmpty
        case .null: return false
        default: return true
        }
    }

    static func evaluateExpression(_ expr: Expression, context: RenderContext) -> IRValue {
        switch expr.type {
        case .literal: return expr.value
        case .binding:
            if let name = expr.value.stringValue { return context.resolve(name) ?? .null }
            return .null
        case .template:
            if let t = expr.value.stringValue { return .string(resolveTemplateString(t, context: context)) }
            return .string("")
        case .comparison: return evaluateComparison(expr.value, context: context)
        case .ternary:
            if let arr = expr.value.arrayValue, arr.count == 3 {
                return evaluateCondition(Expression(type: .literal, value: arr[0]), context: context) ? arr[1] : arr[2]
            }
            return .null
        case .logical: return evaluateLogical(expr.value, context: context)
        }
    }

    // MARK: - Template

    static func resolveTemplateString(_ template: String, context: RenderContext) -> String {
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

    // MARK: - Comparison / Logical

    private static func evaluateComparison(_ value: IRValue, context: RenderContext) -> IRValue {
        guard let arr = value.arrayValue, arr.count == 3 else { return .bool(false) }
        let op = arr[1].stringValue ?? "=="
        switch op {
        case "==": return .bool(arr[0] == arr[2])
        case "!=": return .bool(arr[0] != arr[2])
        case ">":  return .bool((arr[0].doubleValue ?? 0) > (arr[2].doubleValue ?? 0))
        case "<":  return .bool((arr[0].doubleValue ?? 0) < (arr[2].doubleValue ?? 0))
        case ">=": return .bool((arr[0].doubleValue ?? 0) >= (arr[2].doubleValue ?? 0))
        case "<=": return .bool((arr[0].doubleValue ?? 0) <= (arr[2].doubleValue ?? 0))
        default: return .bool(false)
        }
    }

    private static func evaluateLogical(_ value: IRValue, context: RenderContext) -> IRValue {
        guard let arr = value.arrayValue, arr.count >= 2 else { return .bool(false) }
        let op = arr[0].stringValue ?? "&&"
        let operands = arr.dropFirst().map { evaluateCondition(Expression(type: .literal, value: $0), context: context) }
        switch op {
        case "&&": return .bool(operands.allSatisfy { $0 })
        case "||": return .bool(operands.contains { $0 })
        case "!":  return .bool(!(operands.first ?? false))
        default: return .bool(false)
        }
    }

    // MARK: - Misc helpers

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

    private static func parseFontWeight(_ w: String?) -> Font.Weight {
        switch w {
        case "bold": return .bold
        case "semibold": return .semibold
        case "light": return .light
        case "thin": return .thin
        default: return .regular
        }
    }
}

// MARK: - Color Parsing

func parseSwiftUIColor(_ hex: String) -> Color {
    var h = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
    var rgb: UInt64 = 0
    Scanner(string: h).scanHexInt64(&rgb)
    let r, g, b: Double
    if h.count == 3 {
        r = Double((rgb & 0xF00) >> 8) / 15.0
        g = Double((rgb & 0x0F0) >> 4) / 15.0
        b = Double(rgb & 0x00F) / 15.0
    } else {
        r = Double((rgb & 0xFF0000) >> 16) / 255.0
        g = Double((rgb & 0x00FF00) >> 8) / 255.0
        b = Double(rgb & 0x0000FF) / 255.0
    }
    return Color(red: r, green: g, blue: b)
}

#endif
