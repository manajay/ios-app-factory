#if canImport(UIKit)
import UIKit

/// A container view that arranges subviews using Auto Layout
public class LayoutContainer: UIView {

    public enum Axis {
        case horizontal
        case vertical
    }

    private let axis: Axis
    private let spacing: CGFloat
    private let insets: UIEdgeInsets

    /// Create a layout container
    /// - Parameters:
    ///   - axis: Layout direction (.horizontal or .vertical)
    ///   - spacing: Space between arranged views
    ///   - insets: Padding inside the container
    public init(axis: Axis, spacing: CGFloat = 0, insets: UIEdgeInsets = .zero) {
        self.axis = axis
        self.spacing = spacing
        self.insets = insets
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Add a subview and constrain it within this container
    /// - Parameter view: The view to add
    /// - Returns: The added view
    @discardableResult
    public func add(_ view: UIView) -> UIView {
        addSubview(view)
        return view
    }

    /// Arrange views sequentially along the container axis
    /// - Parameter views: Views to arrange
    public func arrange(_ views: [UIView]) {
        guard !views.isEmpty else { return }

        views.forEach { addSubview($0) }

        let firstView = views.first!
        let lastView = views.last!

        // Pin first view to the start edge
        switch axis {
        case .vertical:
            firstView.layout {
                $0.top.equal(to: LayoutAnchor(item: self, attribute: .top), offset: insets.top)
                $0.leading.equal(to: LayoutAnchor(item: self, attribute: .leading), offset: insets.left)
                $0.trailing.equal(to: LayoutAnchor(item: self, attribute: .trailing), offset: -insets.right)
            }
        case .horizontal:
            firstView.layout {
                $0.leading.equal(to: LayoutAnchor(item: self, attribute: .leading), offset: insets.left)
                $0.top.equal(to: LayoutAnchor(item: self, attribute: .top), offset: insets.top)
                $0.bottom.equal(to: LayoutAnchor(item: self, attribute: .bottom), offset: -insets.bottom)
            }
        }

        // Chain views
        for i in 0..<(views.count - 1) {
            let current = views[i]
            let next = views[i + 1]

            switch axis {
            case .vertical:
                next.layout {
                    $0.top.equal(to: LayoutAnchor(item: current, attribute: .bottom), offset: spacing)
                    $0.leading.equal(to: LayoutAnchor(item: self, attribute: .leading), offset: insets.left)
                    $0.trailing.equal(to: LayoutAnchor(item: self, attribute: .trailing), offset: -insets.right)
                }
            case .horizontal:
                next.layout {
                    $0.leading.equal(to: LayoutAnchor(item: current, attribute: .trailing), offset: spacing)
                    $0.top.equal(to: LayoutAnchor(item: self, attribute: .top), offset: insets.top)
                    $0.bottom.equal(to: LayoutAnchor(item: self, attribute: .bottom), offset: -insets.bottom)
                }
            }
        }

        // Pin last view to the end edge
        switch axis {
        case .vertical:
            lastView.layout {
                $0.bottom.equal(to: LayoutAnchor(item: self, attribute: .bottom), offset: -insets.bottom)
            }
        case .horizontal:
            lastView.layout {
                $0.trailing.equal(to: LayoutAnchor(item: self, attribute: .trailing), offset: -insets.right)
            }
        }
    }

    /// Convenience: arrange with variadic views
    public func arrange(_ views: UIView...) {
        arrange(views)
    }
}

// MARK: - Factory Methods

extension LayoutContainer {
    /// Create a vertical stack container
    public static func vertical(spacing: CGFloat = 0, insets: UIEdgeInsets = .zero) -> LayoutContainer {
        LayoutContainer(axis: .vertical, spacing: spacing, insets: insets)
    }

    /// Create a horizontal stack container
    public static func horizontal(spacing: CGFloat = 0, insets: UIEdgeInsets = .zero) -> LayoutContainer {
        LayoutContainer(axis: .horizontal, spacing: spacing, insets: insets)
    }
}
#endif
