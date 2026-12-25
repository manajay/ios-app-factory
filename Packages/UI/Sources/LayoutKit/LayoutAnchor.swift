#if canImport(UIKit)
import UIKit

/// Type-erased wrapper around NSLayoutAnchor for constraint creation
public struct LayoutAnchor {
    private let item: UIView
    private let attribute: NSLayoutConstraint.Attribute

    public init(item: UIView, attribute: NSLayoutConstraint.Attribute) {
        self.item = item
        self.attribute = attribute
    }

    /// The underlying view
    public var view: UIView { item }

    /// The layout attribute
    public var layoutAttribute: NSLayoutConstraint.Attribute { attribute }

    /// Constrain this anchor equal to another with an optional offset
    @discardableResult
    public func equal(to other: LayoutAnchor, offset: CGFloat = 0) -> NSLayoutConstraint {
        let constraint: NSLayoutConstraint
        if let anchor = item.anchor(for: attribute),
           let otherAnchor = other.item.anchor(for: other.attribute) {
            constraint = anchor.constraint(equalTo: otherAnchor, constant: offset)
        } else {
            // Fallback for dimension attributes
            constraint = makeDimensionConstraint(to: other, offset: offset)
        }
        constraint.isActive = true
        return constraint
    }

    /// Constrain this anchor greater-than-or-equal to another
    @discardableResult
    public func greaterThanOrEqual(to other: LayoutAnchor, offset: CGFloat = 0) -> NSLayoutConstraint {
        let constraint: NSLayoutConstraint
        if let anchor = item.anchor(for: attribute),
           let otherAnchor = other.item.anchor(for: other.attribute) {
            constraint = anchor.constraint(greaterThanOrEqualTo: otherAnchor, constant: offset)
        } else {
            constraint = makeDimensionConstraint(to: other, offset: offset)
        }
        constraint.isActive = true
        return constraint
    }

    /// Constrain this anchor less-than-or-equal to another
    @discardableResult
    public func lessThanOrEqual(to other: LayoutAnchor, offset: CGFloat = 0) -> NSLayoutConstraint {
        let constraint: NSLayoutConstraint
        if let anchor = item.anchor(for: attribute),
           let otherAnchor = other.item.anchor(for: other.attribute) {
            constraint = anchor.constraint(lessThanOrEqualTo: otherAnchor, constant: offset)
        } else {
            constraint = makeDimensionConstraint(to: other, offset: offset)
        }
        constraint.isActive = true
        return constraint
    }

    /// Constrain to a constant value (for dimensions)
    @discardableResult
    public func equal(to value: CGFloat) -> NSLayoutConstraint {
        let constraint: NSLayoutConstraint
        if let dimAnchor = item.dimensionAnchor(for: attribute) {
            constraint = dimAnchor.constraint(equalToConstant: value)
        } else {
            // Fallback: create a standard constraint
            constraint = NSLayoutConstraint(
                item: item,
                attribute: attribute,
                relatedBy: .equal,
                toItem: nil,
                attribute: .notAnAttribute,
                multiplier: 1,
                constant: value
            )
        }
        constraint.isActive = true
        return constraint
    }

    private func makeDimensionConstraint(to other: LayoutAnchor, offset: CGFloat) -> NSLayoutConstraint {
        NSLayoutConstraint(
            item: item,
            attribute: attribute,
            relatedBy: .equal,
            toItem: other.item,
            attribute: other.attribute,
            multiplier: 1,
            constant: offset
        )
    }
}

// MARK: - UIView Anchor Helpers

extension UIView {
    /// Returns the NSLayoutAnchor for the given attribute, if applicable
    func anchor(for attribute: NSLayoutConstraint.Attribute) -> NSLayoutAnchor<Any>? {
        switch attribute {
        case .top: return topAnchor as NSLayoutAnchor<Any>
        case .bottom: return bottomAnchor as NSLayoutAnchor<Any>
        case .leading: return leadingAnchor as NSLayoutAnchor<Any>
        case .trailing: return trailingAnchor as NSLayoutAnchor<Any>
        case .centerX: return centerXAnchor as NSLayoutAnchor<Any>
        case .centerY: return centerYAnchor as NSLayoutAnchor<Any>
        case .firstBaseline: return firstBaselineAnchor as NSLayoutAnchor<Any>
        case .lastBaseline: return lastBaselineAnchor as NSLayoutAnchor<Any>
        default: return nil
        }
    }

    /// Returns the NSLayoutDimension for dimension attributes
    func dimensionAnchor(for attribute: NSLayoutConstraint.Attribute) -> NSLayoutDimension? {
        switch attribute {
        case .width: return widthAnchor
        case .height: return heightAnchor
        default: return nil
        }
    }
}
#endif
