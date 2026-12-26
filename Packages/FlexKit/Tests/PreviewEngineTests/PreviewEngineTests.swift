import Testing
import Foundation
@testable import PreviewEngine

@Suite("ComponentConfig Tests")
struct ComponentConfigTests {
    @Test("ComponentConfig can be created")
    func testCreation() {
        let config = ComponentConfig(
            type: "Text",
            props: ["text": AnyCodableValue("Hello")],
            children: nil
        )
        #expect(config.type == "Text")
        #expect(config.props["text"]?.stringValue == "Hello")
    }

    @Test("ComponentConfig can be created from dictionary")
    func testFromDictionary() {
        let dict: [String: Any] = [
            "type": "Button",
            "props": ["title": "Click me"],
            "children": []
        ]
        let config = ComponentConfig(from: dict)
        #expect(config?.type == "Button")
        #expect(config?.props["title"]?.stringValue == "Click me")
    }

    @Test("ComponentConfig returns nil for invalid dictionary")
    func testFromInvalidDictionary() {
        let dict: [String: Any] = ["props": ["text": "Hello"]]
        let config = ComponentConfig(from: dict)
        #expect(config == nil)
    }

    @Test("ComponentConfig with nested children")
    func testNestedChildren() {
        let child = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Child")])
        let parent = ComponentConfig(
            type: "Stack",
            props: ["direction": AnyCodableValue("vertical")],
            children: [child]
        )
        #expect(parent.children?.count == 1)
        #expect(parent.children?.first?.type == "Text")
    }

    @Test("ComponentConfig is Codable")
    func testCodable() throws {
        let original = ComponentConfig(
            type: "View",
            props: [
                "backgroundColor": AnyCodableValue("#FFFFFF"),
                "padding": AnyCodableValue(16)
            ],
            children: [
                ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Hello")])
            ]
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ComponentConfig.self, from: data)

        #expect(decoded.type == "View")
        #expect(decoded.children?.count == 1)
    }
}

@Suite("AnyCodableValue Tests")
struct AnyCodableValueTests {
    @Test("String value works")
    func testString() {
        let value = AnyCodableValue("hello")
        #expect(value.stringValue == "hello")
    }

    @Test("Int value works")
    func testInt() {
        let value = AnyCodableValue(42)
        #expect(value.intValue == 42)
    }

    @Test("Double value works")
    func testDouble() {
        let value = AnyCodableValue(3.14)
        #expect(value.doubleValue == 3.14)
    }

    @Test("Bool value works")
    func testBool() {
        let value = AnyCodableValue(true)
        #expect(value.boolValue == true)
    }

    @Test("AnyCodableValue is Codable")
    func testCodable() throws {
        let original: [String: AnyCodableValue] = [
            "string": AnyCodableValue("test"),
            "int": AnyCodableValue(123),
            "bool": AnyCodableValue(false)
        ]

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode([String: AnyCodableValue].self, from: data)

        #expect(decoded["string"]?.stringValue == "test")
        #expect(decoded["int"]?.intValue == 123)
        #expect(decoded["bool"]?.boolValue == false)
    }

    @Test("AnyCodableValue equality works")
    func testEquality() {
        #expect(AnyCodableValue("a") == AnyCodableValue("a"))
        #expect(AnyCodableValue(1) == AnyCodableValue(1))
        #expect(AnyCodableValue(true) == AnyCodableValue(true))
        #expect(AnyCodableValue("a") != AnyCodableValue("b"))
    }
}

@Suite("PreviewEngine Tests")
struct PreviewEngineTests {
    @Test("PreviewEngine shared instance exists")
    func testSharedInstance() {
        let engine = PreviewEngine.shared
        #expect(engine != nil)
    }

    @Test("Supported types include default components")
    func testSupportedTypes() {
        let engine = PreviewEngine()
        let types = engine.supportedTypes
        #if canImport(UIKit)
        #expect(types.contains("View"))
        #expect(types.contains("Text"))
        #expect(types.contains("Button"))
        #expect(types.contains("Image"))
        #expect(types.contains("Input"))
        #expect(types.contains("Stack"))
        #expect(types.contains("ScrollView"))
        #expect(types.contains("List"))
        #else
        // On non-UIKit platforms, no renderers are registered
        #expect(types.isEmpty)
        #endif
    }

    @Test("Valid component passes validation")
    func testValidateValid() throws {
        let engine = PreviewEngine()
        let config = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Hello")])
        #if canImport(UIKit)
        try engine.validate(component: config)
        // Should not throw
        #else
        // On non-UIKit platforms, validation will fail because no renderers are registered
        #expect(throws: PreviewEngineError.self) {
            try engine.validate(component: config)
        }
        #endif
    }

    @Test("Unknown component type fails validation")
    func testValidateUnknown() {
        let engine = PreviewEngine()
        let config = ComponentConfig(type: "Unknown", props: [:])
        #expect(throws: PreviewEngineError.self) {
            try engine.validate(component: config)
        }
    }

    @Test("Nested components are validated")
    func testValidateNested() {
        let engine = PreviewEngine()
        let invalidChild = ComponentConfig(type: "InvalidType", props: [:])
        #if canImport(UIKit)
        let parent = ComponentConfig(type: "Stack", props: [:], children: [invalidChild])
        #else
        let parent = ComponentConfig(type: "View", props: [:], children: [invalidChild])
        #endif

        #expect(throws: PreviewEngineError.self) {
            try engine.validate(component: parent)
        }
    }

    #if canImport(UIKit)
    @Test("Text component can be rendered")
    func testRenderText() throws {
        let engine = PreviewEngine()
        let config = ComponentConfig(
            type: "Text",
            props: [
                "text": AnyCodableValue("Hello, World!"),
                "fontSize": AnyCodableValue(24),
                "color": AnyCodableValue("#000000")
            ]
        )
        let view = try engine.render(component: config)
        #expect(view is UILabel)
        let label = view as! UILabel
        #expect(label.text == "Hello, World!")
    }

    @Test("Button component can be rendered")
    func testRenderButton() throws {
        let engine = PreviewEngine()
        let config = ComponentConfig(
            type: "Button",
            props: [
                "title": AnyCodableValue("Click Me"),
                "titleColor": AnyCodableValue("#0000FF")
            ]
        )
        let view = try engine.render(component: config)
        #expect(view is UIButton)
        let button = view as! UIButton
        #expect(button.title(for: .normal) == "Click Me")
    }

    @Test("Stack component can be rendered with children")
    func testRenderStack() throws {
        let engine = PreviewEngine()
        let child1 = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("First")])
        let child2 = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Second")])
        let config = ComponentConfig(
            type: "Stack",
            props: ["direction": AnyCodableValue("vertical"), "spacing": AnyCodableValue(8)],
            children: [child1, child2]
        )
        let view = try engine.render(component: config)
        #expect(view is UIStackView)
        let stack = view as! UIStackView
        #expect(stack.arrangedSubviews.count == 2)
    }

    @Test("Input component can be rendered")
    func testRenderInput() throws {
        let engine = PreviewEngine()
        let config = ComponentConfig(
            type: "Input",
            props: [
                "placeholder": AnyCodableValue("Enter text"),
                "keyboardType": AnyCodableValue("email")
            ]
        )
        let view = try engine.render(component: config)
        #expect(view is UITextField)
        let textField = view as! UITextField
        #expect(textField.placeholder == "Enter text")
    }

    @Test("Unknown component throws render error")
    func testRenderUnknown() {
        let engine = PreviewEngine()
        let config = ComponentConfig(type: "Unknown", props: [:])
        #expect(throws: PreviewEngineError.self) {
            try engine.render(component: config)
        }
    }

    @Test("Hot reload updates view")
    func testHotReload() throws {
        let engine = PreviewEngine()
        let config1 = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Original")])
        let view = try engine.render(component: config1)

        let config2 = ComponentConfig(type: "Text", props: ["text": AnyCodableValue("Updated")])
        try engine.hotReload(view: view, component: config2)

        let label = view as! UILabel
        #expect(label.text == "Updated")
    }
    #endif
}

@Suite("PreviewEngineError Tests")
struct PreviewEngineErrorTests {
    @Test("Error descriptions are correct")
    func testErrorDescriptions() {
        #expect(PreviewEngineError.unknownComponentType("Test").errorDescription?.contains("Test") == true)
        #expect(PreviewEngineError.invalidConfig("error").errorDescription?.contains("Invalid") == true)
        #expect(PreviewEngineError.renderError("error").errorDescription?.contains("Render") == true)
    }
}

#if canImport(UIKit)
@Suite("Helper Function Tests")
struct HelperFunctionTests {
    @Test("parseColor handles hex colors")
    func testParseColor() {
        let red = parseColor("#FF0000")
        #expect(red != nil)

        let green = parseColor("00FF00")
        #expect(green != nil)

        let nilColor = parseColor(nil)
        #expect(nilColor == nil)
    }

    @Test("parseFont handles font properties")
    func testParseFont() {
        let props: [String: AnyCodableValue] = [
            "fontSize": AnyCodableValue(20),
            "fontWeight": AnyCodableValue("bold")
        ]
        let font = parseFont(props: props)
        #expect(font.pointSize == 20)
    }

    @Test("parseTextAlignment handles alignments")
    func testParseTextAlignment() {
        #expect(parseTextAlignment("center") == .center)
        #expect(parseTextAlignment("right") == .right)
        #expect(parseTextAlignment("left") == .left)
        #expect(parseTextAlignment(nil) == .left)
    }

    @Test("parseContentMode handles modes")
    func testParseContentMode() {
        #expect(parseContentMode("scaleAspectFit") == .scaleAspectFit)
        #expect(parseContentMode("scaleAspectFill") == .scaleAspectFill)
        #expect(parseContentMode(nil) == .scaleAspectFit)
    }
}
#endif
