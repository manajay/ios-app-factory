#if canImport(UIKit)
import UIKit

extension NSAttributedString {
    /// Create an attributed string with bold styling
    public static func bold(_ text: String, size: CGFloat = 15) -> NSAttributedString {
        let font = UIFont.boldSystemFont(ofSize: size)
        return NSAttributedString(string: text, attributes: [.font: font])
    }

    /// Create an attributed string with italic styling
    public static func italic(_ text: String, size: CGFloat = 15) -> NSAttributedString {
        let font = UIFont.italicSystemFont(ofSize: size)
        return NSAttributedString(string: text, attributes: [.font: font])
    }

    /// Create an attributed string with code styling
    public static func code(_ text: String, size: CGFloat = 14) -> NSAttributedString {
        let font = UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor.systemRed])
    }

    /// Create an attributed string with a custom color
    public func withColor(_ color: UIColor) -> NSAttributedString {
        let mutable = NSMutableAttributedString(attributedString: self)
        mutable.addAttributes([.foregroundColor: color], range: NSRange(location: 0, length: mutable.length))
        return mutable
    }

    /// Create an attributed string with a custom font
    public func withFont(_ font: UIFont) -> NSAttributedString {
        let mutable = NSMutableAttributedString(attributedString: self)
        mutable.addAttributes([.font: font], range: NSRange(location: 0, length: mutable.length))
        return mutable
    }

    /// Concatenate attributed strings
    public static func + (lhs: NSAttributedString, rhs: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: lhs)
        result.append(rhs)
        return result
    }
}

extension NSMutableAttributedString {
    /// Append a styled string segment
    public func appendStyled(_ text: String, font: UIFont, color: UIColor = .label) {
        append(NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        ))
    }
}
#endif
