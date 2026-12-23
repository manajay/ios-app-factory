#if canImport(UIKit)
import UIKit

/// Layout proxy that collects constraints for a view
public final class LayoutProxy {
    public let view: UIView

    public init(view: UIView) {
        self.view = view
        view.translatesAutoresizingMaskIntoConstraints = false
    }

    // MARK: - Positional Anchors

    public var top: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .top)
    }

    public var bottom: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .bottom)
    }

    public var leading: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .leading)
    }

    public var trailing: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .trailing)
    }

    public var left: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .left)
    }

    public var right: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .right)
    }

    public var centerX: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .centerX)
    }

    public var centerY: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .centerY)
    }

    public var firstBaseline: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .firstBaseline)
    }

    public var lastBaseline: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .lastBaseline)
    }

    // MARK: - Dimension Anchors

    public var width: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .width)
    }

    public var height: LayoutAnchor {
        LayoutAnchor(item: view, attribute: .height)
    }

    // MARK: - Composite Anchors

    public var center: CenterAnchor {
        CenterAnchor(item: view)
    }

    public var edges: EdgesAnchor {
        EdgesAnchor(item: view)
    }

    public var size: SizeAnchor {
        SizeAnchor(item: view)
    }
}

// MARK: - Composite Anchor Types

/// Combines centerX + centerY
public struct CenterAnchor {
    public let item: UIView

    public var x: LayoutAnchor { LayoutAnchor(item: item, attribute: .centerX) }
    public var y: LayoutAnchor { LayoutAnchor(item: item, attribute: .centerY) }

    /// Center in another view
    public func equal(to other: UIView) {
        x.equal(to: LayoutAnchor(item: other, attribute: .centerX))
        y.equal(to: LayoutAnchor(item: other, attribute: .centerY))
    }

    /// Center in another view with offset
    public func equal(to other: UIView, offset: CGSize) {
        x.equal(to: LayoutAnchor(item: other, attribute: .centerX), offset: offset.width)
        y.equal(to: LayoutAnchor(item: other, attribute: .centerY), offset: offset.height)
    }
}

/// Combines top, bottom, leading, trailing
public struct EdgesAnchor {
    public let item: UIView

    public var top: LayoutAnchor { LayoutAnchor(item: item, attribute: .top) }
    public var bottom: LayoutAnchor { LayoutAnchor(item: item, attribute: .bottom) }
    public var leading: LayoutAnchor { LayoutAnchor(item: item, attribute: .leading) }
    public var trailing: LayoutAnchor { LayoutAnchor(item: item, attribute: .trailing) }

    /// Pin all edges to another view with optional insets
    public func equal(to other: UIView, insets: UIEdgeInsets = .zero) {
        top.equal(to: LayoutAnchor(item: other, attribute: .top), offset: insets.top)
        bottom.equal(to: LayoutAnchor(item: other, attribute: .bottom), offset: insets.bottom)
        leading.equal(to: LayoutAnchor(item: other, attribute: .leading), offset: insets.left)
        trailing.equal(to: LayoutAnchor(item: other, attribute: .trailing), offset: insets.right)
    }
}

/// Combines width + height
public struct SizeAnchor {
    public let item: UIView

    public var width: LayoutAnchor { LayoutAnchor(item: item, attribute: .width) }
    public var height: LayoutAnchor { LayoutAnchor(item: item, attribute: .height) }

    /// Set both width and height to constants
    public func equal(to size: CGSize) {
        width.equal(to: size.width)
        height.equal(to: size.height)
    }

    /// Set width and height to the same value
    public func equal(to value: CGFloat) {
        width.equal(to: value)
        height.equal(to: value)
    }

    /// Match size to another view
    public func equal(to other: UIView) {
        width.equal(to: LayoutAnchor(item: other, attribute: .width))
        height.equal(to: LayoutAnchor(item: other, attribute: .height))
    }
}

// MARK: - DSL Entry Point

extension UIView {
    /// Apply layout constraints using a closure-based DSL
    /// - Parameter closure: Configuration closure receiving a LayoutProxy
    @discardableResult
    public func layout(_ closure: (LayoutProxy) -> Void) -> Self {
        let proxy = LayoutProxy(view: self)
        closure(proxy)
        return self
    }
}
#endif
