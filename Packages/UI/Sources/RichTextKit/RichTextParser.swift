#if canImport(UIKit)
import UIKit

/// Protocol for parsing text into attributed strings
public protocol RichTextParser {
    /// Parse a plain text string into an attributed string
    /// - Parameter text: The text to parse
    /// - Returns: An NSAttributedString with styling applied
    func parse(_ text: String) -> NSAttributedString
}

/// Default implementation providing base attributes
extension RichTextParser {
    /// Base font for the parsed text
    public var baseFont: UIFont { .systemFont(ofSize: 15) }

    /// Base text color
    public var baseColor: UIColor { .label }
}
#endif
