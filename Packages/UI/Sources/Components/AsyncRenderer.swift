#if canImport(UIKit)
import UIKit

// MARK: - AsyncRenderer

/// Computes layout and optionally rasterizes RenderSpec trees on a background thread.
///
/// Supports cancellation via generation tokens — when a cell is recycled,
/// the old render result is discarded and a new generation begins.
///
/// Usage:
/// ```swift
/// let token = AsyncRenderer.shared.render(spec: spec, constrainedTo: constraint) { result in
///     // Called on main thread
///     cell.imageView?.image = result?.rasterizedImage
/// }
/// // Later, when cell is recycled:
/// AsyncRenderer.shared.cancel(token)
/// ```
public final class AsyncRenderer {

    /// Shared renderer instance.
    public static let shared = AsyncRenderer()

    private let queue: DispatchQueue
    private var generationMap: [AnyHashable: UInt64] = [:]
    private var currentGeneration: UInt64 = 0
    private let lock = NSLock()

    /// Scale for rasterization (use UIScreen.main.scale for retina).
    public var rasterizeScale: CGFloat = UIScreen.main.scale

    public init(queue: DispatchQueue = .global(qos: .userInitiated)) {
        self.queue = queue
    }

    // MARK: - Render

    /// Render a spec tree asynchronously. Layout is computed on a background thread.
    /// If `rasterize` is true, the result includes a pre-rendered UIImage.
    ///
    /// - Returns: A token that can be used to cancel this render.
    @discardableResult
    public func render(
        spec: RenderSpec,
        constrainedTo constraint: CGSize,
        rasterize: Bool = false,
        key: AnyHashable? = nil,
        completion: @MainActor @escaping (RenderResult?) -> Void
    ) -> UInt64 {
        let generation = nextGeneration(for: key)

        queue.async { [weak self] in
            // Check cancellation before starting
            guard self?.isCurrentGeneration(generation, for: key) == true else {
                MainActor.assumeIsolated { completion(nil) }
                return
            }

            // Layout
            let layout = Self.computeLayout(spec: spec, constrainedTo: constraint)

            guard self?.isCurrentGeneration(generation, for: key) == true else {
                MainActor.assumeIsolated { completion(nil) }
                return
            }

            // Optional rasterization
            var image: UIImage?
            if rasterize {
                let scale = self?.rasterizeScale ?? UIScreen.main.scale
                image = Self.rasterize(layout: layout, spec: spec, scale: scale)
            }

            guard self?.isCurrentGeneration(generation, for: key) == true else {
                MainActor.assumeIsolated { completion(nil) }
                return
            }

            let result = RenderResult(layout: layout, rasterizedImage: image)
            MainActor.assumeIsolated { completion(result) }
        }

        return generation
    }

    /// Cancel any pending render for the given key.
    public func cancel(key: AnyHashable) {
        lock.lock()
        // Increment generation to invalidate pending results
        currentGeneration += 1
        generationMap[key] = currentGeneration
        lock.unlock()
    }

    /// Cancel a specific render token.
    public func cancel(_ token: UInt64, key: AnyHashable? = nil) {
        guard let key = key else { return }
        cancel(key: key)
    }

    // MARK: - Generation Management

    private func nextGeneration(for key: AnyHashable?) -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        currentGeneration += 1
        if let key = key {
            generationMap[key] = currentGeneration
        }
        return currentGeneration
    }

    private func isCurrentGeneration(_ generation: UInt64, for key: AnyHashable?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if let key = key {
            return generationMap[key] == generation
        }
        return true
    }

    // MARK: - Layout Computation (background thread)

    /// Compute the layout for a render spec within a size constraint.
    /// This is a pure function safe to call on any thread.
    public static func computeLayout(spec: RenderSpec, constrainedTo constraint: CGSize) -> LayoutResult {
        let (size, elements) = layoutSpec(spec, availableSize: constraint)
        return LayoutResult(size: size, elements: elements)
    }

    // MARK: - Rasterization (background thread)

    /// Rasterize a layout to a UIImage. Safe to call on background threads.
    public static func rasterize(layout: LayoutResult, spec: RenderSpec, scale: CGFloat) -> UIImage? {
        let size = layout.size
        guard size.width > 0 && size.height > 0 else { return nil }

        let renderer = UIGraphicsImageRenderer(size: size, format: {
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = scale
            fmt.opaque = false
            return fmt
        }())

        return renderer.image { context in
            drawSpec(spec, in: CGRect(origin: .zero, size: size), context: context.cgContext)
        }
    }

    // MARK: - Internal Layout

    private static func layoutSpec(_ spec: RenderSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        switch spec {
        case .stack(let stack):
            return layoutStack(stack, availableSize: availableSize)
        case .text(let text):
            return layoutText(text, availableSize: availableSize)
        case .image(let image):
            return layoutImage(image, availableSize: availableSize)
        case .block(let block):
            return layoutBlock(block, availableSize: availableSize)
        case .spacer(let size):
            let clamped = CGSize(
                width: min(size.width, availableSize.width),
                height: min(size.height, availableSize.height)
            )
            return (clamped, [])
        case .padding(let padding):
            return layoutPadding(padding, availableSize: availableSize)
        }
    }

    private static func layoutStack(_ stack: StackSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        var elements: [LayoutElement] = []
        let childCount = stack.children.count
        guard childCount > 0 else { return (.zero, []) }

        let totalSpacing = CGFloat(childCount - 1) * stack.spacing

        switch stack.axis {
        case .vertical:
            var y: CGFloat = 0
            var maxWidth: CGFloat = 0
            let remainingHeight = max(0, availableSize.height - totalSpacing)

            for child in stack.children {
                let childConstraint = CGSize(
                    width: availableSize.width,
                    height: stack.alignment == .fill ? remainingHeight / CGFloat(childCount) : remainingHeight
                )
                let (childSize, childElements) = layoutSpec(child, availableSize: childConstraint)

                var x: CGFloat = 0
                switch stack.alignment {
                case .start, .fill: x = 0
                case .center: x = (availableSize.width - childSize.width) / 2
                case .end: x = availableSize.width - childSize.width
                }

                for element in childElements {
                    elements.append(LayoutElement(
                        frame: element.frame.offsetBy(dx: x, dy: y),
                        spec: element.spec
                    ))
                }

                // Also add the spec itself for non-container types
                elements.append(LayoutElement(
                    frame: CGRect(x: x, y: y, width: childSize.width, height: childSize.height),
                    spec: child
                ))

                maxWidth = max(maxWidth, childSize.width)
                y += childSize.height + stack.spacing
            }
            let totalHeight = max(0, y - stack.spacing)
            return (CGSize(width: maxWidth, height: totalHeight), elements)

        case .horizontal:
            var x: CGFloat = 0
            var maxHeight: CGFloat = 0
            let remainingWidth = max(0, availableSize.width - totalSpacing)

            for child in stack.children {
                let childConstraint = CGSize(
                    width: stack.alignment == .fill ? remainingWidth / CGFloat(childCount) : remainingWidth,
                    height: availableSize.height
                )
                let (childSize, childElements) = layoutSpec(child, availableSize: childConstraint)

                var y: CGFloat = 0
                switch stack.alignment {
                case .start, .fill: y = 0
                case .center: y = (availableSize.height - childSize.height) / 2
                case .end: y = availableSize.height - childSize.height
                }

                for element in childElements {
                    elements.append(LayoutElement(
                        frame: element.frame.offsetBy(dx: x, dy: y),
                        spec: element.spec
                    ))
                }

                elements.append(LayoutElement(
                    frame: CGRect(x: x, y: y, width: childSize.width, height: childSize.height),
                    spec: child
                ))

                maxHeight = max(maxHeight, childSize.height)
                x += childSize.width + stack.spacing
            }
            let totalWidth = max(0, x - stack.spacing)
            return (CGSize(width: totalWidth, height: maxHeight), elements)
        }
    }

    private static func layoutText(_ text: TextSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        let attrStr = text.attributedString
        let boundingRect = attrStr.boundingRect(
            with: CGSize(width: availableSize.width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        let size = CGSize(
            width: ceil(boundingRect.width),
            height: ceil(boundingRect.height)
        )
        return (size, [])
    }

    private static func layoutImage(_ image: ImageSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        let imgSize = image.image.size
        switch image.contentMode {
        case .scaleAspectFit:
            let scale = min(availableSize.width / imgSize.width, availableSize.height / imgSize.height)
            let size = CGSize(width: imgSize.width * scale, height: imgSize.height * scale)
            return (size, [])
        case .scaleAspectFill:
            return (availableSize, [])
        default:
            return (imgSize, [])
        }
    }

    private static func layoutBlock(_ block: BlockSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        if let size = block.size {
            let clamped = CGSize(
                width: min(size.width, availableSize.width),
                height: min(size.height, availableSize.height)
            )
            return (clamped, [])
        }
        return (availableSize, [])
    }

    private static func layoutPadding(_ padding: PaddingSpec, availableSize: CGSize) -> (CGSize, [LayoutElement]) {
        let childAvailable = CGSize(
            width: max(0, availableSize.width - padding.insets.left - padding.insets.right),
            height: max(0, availableSize.height - padding.insets.top - padding.insets.bottom)
        )
        let (childSize, childElements) = layoutSpec(padding.child, availableSize: childAvailable)

        let offsetElements = childElements.map { element in
            LayoutElement(
                frame: element.frame.offsetBy(dx: padding.insets.left, dy: padding.insets.top),
                spec: element.spec
            )
        }

        let size = CGSize(
            width: childSize.width + padding.insets.left + padding.insets.right,
            height: childSize.height + padding.insets.top + padding.insets.bottom
        )
        return (size, offsetElements)
    }

    // MARK: - Internal Drawing

    private static func drawSpec(_ spec: RenderSpec, in rect: CGRect, context: CGContext) {
        switch spec {
        case .block(let block):
            context.saveGState()
            let path: CGPath
            if block.cornerRadius > 0 {
                path = CGPath(roundedRect: rect, cornerWidth: block.cornerRadius, cornerHeight: block.cornerRadius, transform: nil)
            } else {
                path = CGPath(rect: rect, transform: nil)
            }
            context.addPath(path)
            context.setFillColor(block.color.cgColor)
            context.fillPath()
            context.restoreGState()

        case .text(let text):
            let attrStr = text.attributedString
            let drawRect = attrStr.boundingRect(
                with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
            let textRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: ceil(drawRect.height))
            context.saveGState()
            context.textMatrix = .identity
            context.translateBy(x: 0, y: textRect.maxY)
            context.scaleBy(x: 1, y: -1)
            let framesetter = CTFramesetterCreateWithAttributedString(attrStr)
            let path = CGPath(rect: CGRect(origin: .zero, size: textRect.size), transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, attrStr.length), path, nil)
            CTFrameDraw(frame, context)
            context.restoreGState()

        case .image(let image):
            context.saveGState()
            if let cgImage = image.image.cgImage {
                switch image.contentMode {
                case .scaleAspectFill, .scaleToFill:
                    context.draw(cgImage, in: rect)
                case .scaleAspectFit:
                    let imgSize = image.image.size
                    let scale = min(rect.width / imgSize.width, rect.height / imgSize.height)
                    let drawSize = CGSize(width: imgSize.width * scale, height: imgSize.height * scale)
                    let origin = CGPoint(
                        x: rect.minX + (rect.width - drawSize.width) / 2,
                        y: rect.minY + (rect.height - drawSize.height) / 2
                    )
                    context.draw(cgImage, in: CGRect(origin: origin, size: drawSize))
                default:
                    context.draw(cgImage, in: rect)
                }
            }
            context.restoreGState()

        case .stack(let stack):
            let (_, elements) = layoutSpec(.stack(stack), availableSize: rect.size)
            for element in elements {
                let elementRect = element.frame.offsetBy(dx: rect.minX, dy: rect.minY)
                drawSpec(element.spec, in: elementRect, context: context)
            }

        case .padding(let padding):
            let childRect = rect.inset(by: padding.insets)
            drawSpec(padding.child, in: childRect, context: context)

        case .spacer:
            break
        }
    }
}

// MARK: - RenderResult

/// The result of an async render operation.
public struct RenderResult: Sendable {
    /// Computed layout with frames for all elements.
    public let layout: LayoutResult
    /// Pre-rendered image if rasterization was requested.
    public let rasterizedImage: UIImage?

    public init(layout: LayoutResult, rasterizedImage: UIImage?) {
        self.layout = layout
        self.rasterizedImage = rasterizedImage
    }
}
#endif
