import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The preview engine for rendering UI components from JSON configuration.
///
/// Usage:
/// ```swift
/// let engine = PreviewEngine.shared
/// let config = ComponentConfig(type: "Text", props: ["text": "Hello"])
/// #if canImport(UIKit)
/// let view = try engine.render(component: config)
/// #endif
/// ```
public final class PreviewEngine: @unchecked Sendable {
    /// Shared singleton instance.
    public static let shared = PreviewEngine()

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// Registered component renderers.
    private var renderers: [String: ComponentRenderer] = [:]

    /// Creates a new preview engine.
    public init() {
        registerDefaultRenderers()
    }

    /// Registers a custom component renderer.
    ///
    /// - Parameters:
    ///   - type: The component type name.
    ///   - renderer: The renderer to register.
    public func register(type: String, renderer: ComponentRenderer) {
        lock.lock()
        defer { lock.unlock() }
        renderers[type] = renderer
    }

    #if canImport(UIKit)
    /// Renders a component configuration into a UIView.
    ///
    /// - Parameter component: The component configuration.
    /// - Returns: The rendered UIView.
    /// - Throws: `PreviewEngineError` if rendering fails.
    public func render(component: ComponentConfig) throws -> UIView {
        lock.lock()
        let renderer = renderers[component.type]
        lock.unlock()

        guard let renderer = renderer else {
            throw PreviewEngineError.unknownComponentType(component.type)
        }

        return try renderer.render(config: component, engine: self)
    }

    /// Hot reloads a component with a new configuration.
    ///
    /// - Parameters:
    ///   - view: The existing view to update.
    ///   - component: The new component configuration.
    /// - Throws: `PreviewEngineError` if reload fails.
    public func hotReload(view: UIView, component: ComponentConfig) throws {
        lock.lock()
        let renderer = renderers[component.type]
        lock.unlock()

        guard let renderer = renderer else {
            throw PreviewEngineError.unknownComponentType(component.type)
        }

        try renderer.update(view: view, config: component, engine: self)
    }
    #endif

    /// Validates a component configuration.
    ///
    /// - Parameter component: The component configuration to validate.
    /// - Throws: `PreviewEngineError` if validation fails.
    public func validate(component: ComponentConfig) throws {
        lock.lock()
        let renderer = renderers[component.type]
        lock.unlock()

        guard renderer != nil else {
            throw PreviewEngineError.unknownComponentType(component.type)
        }

        // Validate children recursively
        if let children = component.children {
            for child in children {
                try validate(component: child)
            }
        }
    }

    /// Gets the list of supported component types.
    public var supportedTypes: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(renderers.keys).sorted()
    }

    // MARK: - Private

    #if canImport(UIKit)
    private func registerDefaultRenderers() {
        renderers["View"] = FlexViewRenderer()
        renderers["Text"] = FlexTextRenderer()
        renderers["Button"] = FlexButtonRenderer()
        renderers["Image"] = FlexImageRenderer()
        renderers["Input"] = FlexInputRenderer()
        renderers["Stack"] = FlexStackRenderer()
        renderers["ScrollView"] = FlexScrollViewRenderer()
        renderers["List"] = FlexListRenderer()
    }
    #else
    private func registerDefaultRenderers() {
        // No renderers available on this platform
    }
    #endif
}

/// Protocol for component renderers.
public protocol ComponentRenderer: Sendable {
    #if canImport(UIKit)
    /// Renders a component configuration into a UIView.
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView

    /// Updates an existing view with a new configuration.
    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws
    #endif
}

// MARK: - Default Renderers

#if canImport(UIKit)
/// Renderer for container View components.
final class FlexViewRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let view = UIView()
        view.backgroundColor = parseColor(config.props["backgroundColor"]?.stringValue) ?? .white

        applyCommonProps(view: view, props: config.props)

        // Render children
        if let children = config.children {
            for child in children {
                let childView = try engine.render(component: child)
                view.addSubview(childView)
            }
        }

        return view
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        view.backgroundColor = parseColor(config.props["backgroundColor"]?.stringValue) ?? .white
        applyCommonProps(view: view, props: config.props)
    }
}

/// Renderer for Text components.
final class FlexTextRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let label = UILabel()
        label.text = config.props["text"]?.stringValue ?? ""
        label.textColor = parseColor(config.props["color"]?.stringValue) ?? .black
        label.font = parseFont(props: config.props)
        label.numberOfLines = config.props["numberOfLines"]?.intValue ?? 1
        label.textAlignment = parseTextAlignment(config.props["alignment"]?.stringValue)

        applyCommonProps(view: label, props: config.props)
        return label
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let label = view as? UILabel else { return }
        label.text = config.props["text"]?.stringValue ?? ""
        label.textColor = parseColor(config.props["color"]?.stringValue) ?? .black
        label.font = parseFont(props: config.props)
    }
}

/// Renderer for Button components.
final class FlexButtonRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let button = UIButton(type: .system)
        button.setTitle(config.props["title"]?.stringValue ?? "Button", for: .normal)
        button.setTitleColor(parseColor(config.props["titleColor"]?.stringValue) ?? .systemBlue, for: .normal)
        button.backgroundColor = parseColor(config.props["backgroundColor"]?.stringValue)

        if let cornerRadius = config.props["cornerRadius"]?.doubleValue {
            button.layer.cornerRadius = CGFloat(cornerRadius)
        }

        applyCommonProps(view: button, props: config.props)
        return button
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let button = view as? UIButton else { return }
        button.setTitle(config.props["title"]?.stringValue ?? "Button", for: .normal)
        button.setTitleColor(parseColor(config.props["titleColor"]?.stringValue) ?? .systemBlue, for: .normal)
    }
}

/// Renderer for Image components.
final class FlexImageRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let imageView = UIImageView()
        imageView.contentMode = parseContentMode(config.props["contentMode"]?.stringValue)
        imageView.clipsToBounds = true

        if let cornerRadius = config.props["cornerRadius"]?.doubleValue {
            imageView.layer.cornerRadius = CGFloat(cornerRadius)
        }

        // Load image from name or URL
        if let imageName = config.props["imageName"]?.stringValue {
            imageView.image = UIImage(named: imageName)
        } else if let urlString = config.props["url"]?.stringValue,
                  let url = URL(string: urlString) {
            // Async loading would be better, but for preview this is fine
            if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                imageView.image = image
            }
        }

        applyCommonProps(view: imageView, props: config.props)
        return imageView
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let imageView = view as? UIImageView else { return }
        imageView.contentMode = parseContentMode(config.props["contentMode"]?.stringValue)
    }
}

/// Renderer for Input components.
final class FlexInputRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let textField = UITextField()
        textField.placeholder = config.props["placeholder"]?.stringValue
        textField.text = config.props["text"]?.stringValue
        textField.textColor = parseColor(config.props["color"]?.stringValue) ?? .black
        textField.font = parseFont(props: config.props)
        textField.borderStyle = .roundedRect

        if let keyboardType = config.props["keyboardType"]?.stringValue {
            switch keyboardType {
            case "email": textField.keyboardType = .emailAddress
            case "number": textField.keyboardType = .numberPad
            case "phone": textField.keyboardType = .phonePad
            default: textField.keyboardType = .default
            }
        }

        applyCommonProps(view: textField, props: config.props)
        return textField
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let textField = view as? UITextField else { return }
        textField.placeholder = config.props["placeholder"]?.stringValue
        textField.text = config.props["text"]?.stringValue
    }
}

/// Renderer for Stack components.
final class FlexStackRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let axis: NSLayoutConstraint.Axis = config.props["direction"]?.stringValue == "horizontal" ? .horizontal : .vertical
        let stack = UIStackView()
        stack.axis = axis
        stack.spacing = config.props["spacing"]?.doubleValue.map { CGFloat($0) } ?? 8
        stack.alignment = parseStackAlignment(config.props["alignment"]?.stringValue)
        stack.distribution = .fill

        applyCommonProps(view: stack, props: config.props)

        // Render children
        if let children = config.children {
            for child in children {
                let childView = try engine.render(component: child)
                stack.addArrangedSubview(childView)
            }
        }

        return stack
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let stack = view as? UIStackView else { return }
        stack.spacing = config.props["spacing"]?.doubleValue.map { CGFloat($0) } ?? 8
    }
}

/// Renderer for ScrollView components.
final class FlexScrollViewRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        let scrollView = UIScrollView()
        scrollView.showsHorizontalScrollIndicator = config.props["showsHorizontalIndicator"]?.boolValue ?? true
        scrollView.showsVerticalScrollIndicator = config.props["showsVerticalIndicator"]?.boolValue ?? true

        // Create content view for children
        let contentView = UIView()
        scrollView.addSubview(contentView)

        if let children = config.children {
            var yOffset: CGFloat = 0
            for child in children {
                let childView = try engine.render(component: child)
                contentView.addSubview(childView)
                childView.frame.origin.y = yOffset
                yOffset += childView.frame.height + 8
            }
        }

        applyCommonProps(view: scrollView, props: config.props)
        return scrollView
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        guard let scrollView = view as? UIScrollView else { return }
        scrollView.showsHorizontalScrollIndicator = config.props["showsHorizontalIndicator"]?.boolValue ?? true
        scrollView.showsVerticalScrollIndicator = config.props["showsVerticalIndicator"]?.boolValue ?? true
    }
}

/// Renderer for List components.
final class FlexListRenderer: ComponentRenderer {
    func render(config: ComponentConfig, engine: PreviewEngine) throws -> UIView {
        // For preview, we render a simple vertical stack
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 1

        applyCommonProps(view: stack, props: config.props)

        // Render children as list items
        if let children = config.children {
            for child in children {
                let childView = try engine.render(component: child)
                let container = UIView()
                container.backgroundColor = .white
                container.addSubview(childView)
                stack.addArrangedSubview(container)
            }
        }

        return stack
    }

    func update(view: UIView, config: ComponentConfig, engine: PreviewEngine) throws {
        // List update is complex; for preview, we just re-render
    }
}

// MARK: - Helper Functions

func parseColor(_ hex: String?) -> UIColor? {
    guard let hex = hex else { return nil }

    var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

    var rgb: UInt64 = 0
    Scanner(string: hexSanitized).scanHexInt64(&rgb)

    let r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
    let g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
    let b = CGFloat(rgb & 0x0000FF) / 255.0

    return UIColor(red: r, green: g, blue: b, alpha: 1.0)
}

func parseFont(props: [String: AnyCodableValue]) -> UIFont {
    let size = props["fontSize"]?.doubleValue.map { CGFloat($0) } ?? 17
    let weight: UIFont.Weight

    switch props["fontWeight"]?.stringValue {
    case "bold": weight = .bold
    case "semibold": weight = .semibold
    case "light": weight = .light
    case "thin": weight = .thin
    default: weight = .regular
    }

    return UIFont.systemFont(ofSize: size, weight: weight)
}

func parseTextAlignment(_ alignment: String?) -> NSTextAlignment {
    switch alignment {
    case "center": return .center
    case "right": return .right
    case "justified": return .justified
    default: return .left
    }
}

func parseContentMode(_ mode: String?) -> UIView.ContentMode {
    switch mode {
    case "scaleAspectFit": return .scaleAspectFit
    case "scaleAspectFill": return .scaleAspectFill
    case "scaleToFill": return .scaleToFill
    case "center": return .center
    default: return .scaleAspectFit
    }
}

func parseStackAlignment(_ alignment: String?) -> UIStackView.Alignment {
    switch alignment {
    case "center": return .center
    case "leading": return .leading
    case "trailing": return .trailing
    case "fill": return .fill
    default: return .fill
    }
}

func applyCommonProps(view: UIView, props: [String: AnyCodableValue]) {
    if let padding = props["padding"]?.doubleValue {
        view.layoutMargins = UIEdgeInsets(
            top: CGFloat(padding),
            left: CGFloat(padding),
            bottom: CGFloat(padding),
            right: CGFloat(padding)
        )
    }

    if let cornerRadius = props["cornerRadius"]?.doubleValue {
        view.layer.cornerRadius = CGFloat(cornerRadius)
        view.layer.masksToBounds = true
    }

    if let borderWidth = props["borderWidth"]?.doubleValue {
        view.layer.borderWidth = CGFloat(borderWidth)
    }

    if let borderColor = props["borderColor"]?.stringValue {
        view.layer.borderColor = parseColor(borderColor)?.cgColor
    }

    if let alpha = props["opacity"]?.doubleValue {
        view.alpha = CGFloat(alpha)
    }
}
#endif
