#if canImport(UIKit)
import UIKit

/// A text parser that handles basic Markdown-style syntax:
/// - `**bold**` for bold text
/// - `*italic*` for italic text
/// - `` `code` `` for inline code
public struct DefaultRichTextParser: RichTextParser {

    public let baseFont: UIFont
    public let baseColor: UIColor
    public let boldFont: UIFont
    public let italicFont: UIFont
    public let codeFont: UIFont
    public let codeColor: UIColor

    public init(
        baseFont: UIFont = .systemFont(ofSize: 15),
        baseColor: UIColor = .label,
        boldFont: UIFont? = nil,
        italicFont: UIFont? = nil,
        codeFont: UIFont = .monospacedSystemFont(ofSize: 14, weight: .regular),
        codeColor: UIColor = .systemRed
    ) {
        self.baseFont = baseFont
        self.baseColor = baseColor
        self.boldFont = boldFont ?? UIFont(descriptor: baseFont.fontDescriptor.withSymbolicTraits(.traitBold) ?? baseFont.fontDescriptor, size: baseFont.pointSize)
        self.italicFont = italicFont ?? UIFont(descriptor: baseFont.fontDescriptor.withSymbolicTraits(.traitItalic) ?? baseFont.fontDescriptor, size: baseFont.pointSize)
        self.codeFont = codeFont
        self.codeColor = codeColor
    }

    public func parse(_ text: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        var remaining = text[text.startIndex...]

        while !remaining.isEmpty {
            if let match = findFirstMatch(in: remaining) {
                // Append text before the match
                let beforeEnd = remaining.index(remaining.startIndex, offsetBy: match.rangeOffset)
                if remaining.startIndex < beforeEnd {
                    let before = String(remaining[remaining.startIndex..<beforeEnd])
                    result.append(makeBaseString(before))
                }

                // Append the styled match (without markers)
                let contentRange = Range(
                    remaining.index(remaining.startIndex, offsetBy: match.rangeOffset + match.markerLength),
                    remaining.index(remaining.startIndex, offsetBy: match.rangeOffset + match.rangeOffset2 - match.markerLength)
                )
                let content = String(remaining[contentRange])
                result.append(makeStyledString(content, style: match.style))

                // Advance past the match
                remaining = remaining[remaining.index(remaining.startIndex, offsetBy: match.rangeOffset + match.rangeOffset2)...]
            } else {
                // No more matches, append the rest
                result.append(makeBaseString(String(remaining)))
                break
            }
        }

        return result
    }

    private func makeBaseString(_ text: String) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [.font: baseFont, .foregroundColor: baseColor]
        )
    }

    private func makeStyledString(_ text: String, style: TextStyle) -> NSAttributedString {
        let font: UIFont
        let color: UIColor

        switch style {
        case .bold:
            font = boldFont
            color = baseColor
        case .italic:
            font = italicFont
            color = baseColor
        case .code:
            font = codeFont
            color = codeColor
        }

        return NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        )
    }

    // MARK: - Pattern Matching

    private enum TextStyle {
        case bold
        case italic
        case code
    }

    private struct StyleMatch {
        let rangeOffset: Int
        let rangeOffset2: Int // end offset
        let markerLength: Int
        let style: TextStyle
    }

    private func findFirstMatch(in text: Substring) -> StyleMatch? {
        let str = String(text)
        var earliest: StyleMatch?

        // Bold: **text**
        if let range = str.range(of: "\\*\\*[^*]+\\*\\*", options: .regularExpression) {
            let start = str.distance(from: str.startIndex, to: range.lowerBound)
            let end = str.distance(from: str.startIndex, to: range.upperBound)
            let match = StyleMatch(rangeOffset: start, rangeOffset2: end, markerLength: 2, style: .bold)
            if earliest == nil || start < earliest!.rangeOffset {
                earliest = match
            }
        }

        // Code: `text`
        if let range = str.range(of: "`[^`]+`", options: .regularExpression) {
            let start = str.distance(from: str.startIndex, to: range.lowerBound)
            let end = str.distance(from: str.startIndex, to: range.upperBound)
            let match = StyleMatch(rangeOffset: start, rangeOffset2: end, markerLength: 1, style: .code)
            if earliest == nil || start < earliest!.rangeOffset {
                earliest = match
            }
        }

        // Italic: *text* (but not **)
        if let range = str.range(of: "(?<!\\*)\\*(?!\\*)[^*]+\\*(?!\\*)", options: .regularExpression) {
            let start = str.distance(from: str.startIndex, to: range.lowerBound)
            let end = str.distance(from: str.startIndex, to: range.upperBound)
            let match = StyleMatch(rangeOffset: start, rangeOffset2: end, markerLength: 1, style: .italic)
            if earliest == nil || start < earliest!.rangeOffset {
                earliest = match
            }
        }

        return earliest
    }
}
#endif
