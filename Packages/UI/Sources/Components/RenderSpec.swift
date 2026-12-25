#if canImport(UIKit)
import UIKit

// MARK: - RenderSpec

/// A Sendable description of renderable content.
///
/// Value types that can be safely computed on background threads.
/// The renderer walks the spec tree, computes layout, and optionally rasterizes.
public indirect enum RenderSpec: Sendable {

    /// A stack of children along an axis (similar to UIStackView).
    case stack(StackSpec)

    /// A text element with pre-computed layout.
    case text(TextSpec)

    /// An image element.
    case image(ImageSpec)

    /// A solid-color rounded rectangle background.
    case block(BlockSpec)

    /// Empty space with fixed size.
    case spacer(CGSize)

    /// A spec wrapped with padding.
    case padding(PaddingSpec)
}

// MARK: - StackSpec

/// Layout direction for stack specs.
public enum StackAxis: Sendable {
    case horizontal, vertical
}

/// Alignment perpendicular to the stack axis.
public enum StackAlignment: Sendable {
    case start, center, end, fill
}

public struct StackSpec: Sendable {
    public var axis: StackAxis
    public var spacing: CGFloat
    public var alignment: StackAlignment
    public var children: [RenderSpec]

    public init(
        axis: StackAxis,
        spacing: CGFloat = 0,
        alignment: StackAlignment = .start,
        children: [RenderSpec]
    ) {
        self.axis = axis
        self.spacing = spacing
        self.alignment = alignment
        self.children = children
    }
}

// MARK: - TextSpec

/// Describes a text element with all information needed for background measurement.
public struct TextSpec: Sendable {
    public var attributedString: NSAttributedString
    public var maximumNumberOfLines: Int
    public var lineBreakMode: NSLineBreakMode

    public init(
        text: String,
        font: UIFont,
        color: UIColor = .label,
        maximumNumberOfLines: Int = 0,
        lineBreakMode: NSLineBreakMode = .byWordWrapping
    ) {
        self.attributedString = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        )
        self.maximumNumberOfLines = maximumNumberOfLines
        self.lineBreakMode = lineBreakMode
    }

    public init(
        attributedString: NSAttributedString,
        maximumNumberOfLines: Int = 0,
        lineBreakMode: NSLineBreakMode = .byWordWrapping
    ) {
        self.attributedString = attributedString
        self.maximumNumberOfLines = maximumNumberOfLines
        self.lineBreakMode = lineBreakMode
    }
}

// MARK: - ImageSpec

/// An image element. The image itself is UIImage (Sendable on iOS 15+).
public struct ImageSpec: Sendable {
    public var image: UIImage
    public var contentMode: UIView.ContentMode

    public init(image: UIImage, contentMode: UIView.ContentMode = .scaleAspectFill) {
        self.image = image
        self.contentMode = contentMode
    }
}

// MARK: - BlockSpec

/// A solid-color rounded rectangle, used for backgrounds.
public struct BlockSpec: Sendable {
    public var color: UIColor
    public var cornerRadius: CGFloat
    public var size: CGSize?

    public init(color: UIColor, cornerRadius: CGFloat = 0, size: CGSize? = nil) {
        self.color = color
        self.cornerRadius = cornerRadius
        self.size = size
    }
}

// MARK: - PaddingSpec

/// Wraps a child spec with insets.
public struct PaddingSpec: Sendable {
    public var insets: UIEdgeInsets
    public var child: RenderSpec

    public init(insets: UIEdgeInsets, child: RenderSpec) {
        self.insets = insets
        self.child = child
    }
}

// MARK: - LayoutResult

/// The result of background layout computation.
public struct LayoutResult: Sendable {
    /// Total computed size.
    public let size: CGSize
    /// Ordered sub-elements with their frames and spec references.
    public let elements: [LayoutElement]

    public init(size: CGSize, elements: [LayoutElement]) {
        self.size = size
        self.elements = elements
    }
}

/// A positioned element in the layout tree.
public struct LayoutElement: Sendable {
    public let frame: CGRect
    public let spec: RenderSpec

    public init(frame: CGRect, spec: RenderSpec) {
        self.frame = frame
        self.spec = spec
    }
}
#endif
