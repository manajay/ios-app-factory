import XCTest
@testable import RichTextKit

#if canImport(UIKit)
import UIKit

final class RichTextKitTests: XCTestCase {

    // MARK: - DefaultRichTextParser Tests

    func testParsePlain() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("Hello World")
        XCTAssertEqual(result.string, "Hello World")
    }

    func testParseBold() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("**bold text**")
        XCTAssertEqual(result.string, "bold text")

        let attrs = result.attributes(at: 0, effectiveRange: nil)
        let font = attrs[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testParseItalic() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("*italic text*")
        XCTAssertEqual(result.string, "italic text")

        let attrs = result.attributes(at: 0, effectiveRange: nil)
        let font = attrs[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitItalic))
    }

    func testParseCode() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("`code text`")
        XCTAssertEqual(result.string, "code text")

        let attrs = result.attributes(at: 0, effectiveRange: nil)
        let color = attrs[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .systemRed)
    }

    func testParseMixedContent() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("Hello **bold** world")
        XCTAssertEqual(result.string, "Hello bold world")
        XCTAssertEqual(result.length, 16)
    }

    func testParseNoMarkers() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("Plain text only")
        XCTAssertEqual(result.string, "Plain text only")
    }

    func testParseEmptyString() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("")
        XCTAssertEqual(result.string, "")
        XCTAssertEqual(result.length, 0)
    }

    func testParseMultipleBold() throws {
        let parser = DefaultRichTextParser()
        let result = parser.parse("**first** and **second**")
        XCTAssertEqual(result.string, "first and second")
    }

    // MARK: - MarkdownRenderer Tests

    func testRendererShared() {
        let renderer = MarkdownRenderer.shared
        XCTAssertNotNil(renderer)
    }

    func testRendererRender() {
        let renderer = MarkdownRenderer()
        let result = renderer.render("**hello**")
        XCTAssertEqual(result.string, "hello")
    }

    func testRendererMakeLabel() {
        let renderer = MarkdownRenderer()
        let label = renderer.makeLabel("**bold** label")
        XCTAssertNotNil(label.attributedText)
        XCTAssertEqual(label.attributedText?.string, "bold label")
        XCTAssertEqual(label.numberOfLines, 0)
        XCTAssertFalse(label.translatesAutoresizingMaskIntoConstraints)
    }

    func testRendererRenderIntoLabel() {
        let renderer = MarkdownRenderer()
        let label = UILabel()
        let result = renderer.render("*italic*", into: label)
        XCTAssertTrue(result === label)
        XCTAssertEqual(label.attributedText?.string, "italic")
    }

    func testRendererRenderIntoTextView() {
        let renderer = MarkdownRenderer()
        let textView = UITextView()
        let result = renderer.render("`code`", into: textView)
        XCTAssertTrue(result === textView)
        XCTAssertEqual(textView.attributedText?.string, "code")
        XCTAssertFalse(textView.isEditable)
    }

    // MARK: - AttributedString+Extensions Tests

    func testBoldExtension() {
        let attr = NSAttributedString.bold("test", size: 17)
        XCTAssertEqual(attr.string, "test")
        let font = attr.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertTrue(font?.fontDescriptor.symbolicTraits.contains(.traitBold) ?? false)
    }

    func testItalicExtension() {
        let attr = NSAttributedString.italic("test", size: 14)
        XCTAssertEqual(attr.string, "test")
        let font = attr.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertTrue(font?.fontDescriptor.symbolicTraits.contains(.traitItalic) ?? false)
    }

    func testCodeExtension() {
        let attr = NSAttributedString.code("test")
        XCTAssertEqual(attr.string, "test")
        let color = attr.attributes(at: 0, effectiveRange: nil)[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .systemRed)
    }

    func testWithColor() {
        let attr = NSAttributedString(string: "test").withColor(.blue)
        let color = attr.attributes(at: 0, effectiveRange: nil)[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .blue)
    }

    func testWithFont() {
        let font = UIFont.systemFont(ofSize: 20)
        let attr = NSAttributedString(string: "test").withFont(font)
        let resultFont = attr.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertEqual(resultFont, font)
    }

    func testConcatenation() {
        let a = NSAttributedString(string: "Hello ")
        let b = NSAttributedString(string: "World")
        let result = a + b
        XCTAssertEqual(result.string, "Hello World")
    }

    func testAppendStyled() {
        let mutable = NSMutableAttributedString()
        mutable.appendStyled("styled", font: .boldSystemFont(ofSize: 15), color: .red)
        XCTAssertEqual(mutable.string, "styled")
        let attrs = mutable.attributes(at: 0, effectiveRange: nil)
        let color = attrs[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .red)
    }
}
#endif
