#if canImport(UIKit)
import UIKit

/// Renders Markdown-style text into styled views
public final class MarkdownRenderer {

    /// Shared renderer instance
    public static let shared = MarkdownRenderer()

    private let parser: RichTextParser

    /// Create a renderer with a custom parser
    public init(parser: RichTextParser = DefaultRichTextParser()) {
        self.parser = parser
    }

    /// Render text into an NSAttributedString
    /// - Parameter text: The text to render
    /// - Returns: Attributed string with styling
    public func render(_ text: String) -> NSAttributedString {
        parser.parse(text)
    }

    /// Render text into a UILabel
    /// - Parameters:
    ///   - text: The text to render
    ///   - label: The label to configure
    /// - Returns: The configured label
    @discardableResult
    public func render(_ text: String, into label: UILabel) -> UILabel {
        label.attributedText = render(text)
        label.numberOfLines = 0
        return label
    }

    /// Create a UILabel with rendered text
    /// - Parameter text: The text to render
    /// - Returns: A configured UILabel
    public func makeLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        return render(text, into: label)
    }

    /// Render text into a UITextView
    /// - Parameters:
    ///   - text: The text to render
    ///   - textView: The text view to configure
    /// - Returns: The configured text view
    @discardableResult
    public func render(_ text: String, into textView: UITextView) -> UITextView {
        textView.attributedText = render(text)
        textView.isEditable = false
        textView.isSelectable = true
        return textView
    }
}
#endif
