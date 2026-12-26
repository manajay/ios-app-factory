import XCTest
@testable import FlexRenderer

final class IRParserTests: XCTestCase {
    func testParseSimpleIR() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "TestComponent",
            "props": [],
            "state": [],
            "effects": [],
            "root": {
                "type": "View",
                "props": {},
                "children": [
                    { "type": "Text", "props": {}, "children": ["Hello World"] }
                ]
            },
            "styles": {},
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        XCTAssertEqual(ir.version, "1.0")
        XCTAssertEqual(ir.type, "component")
        XCTAssertEqual(ir.name, "TestComponent")
        XCTAssertEqual(ir.root.type, "View")
        XCTAssertEqual(ir.root.children.count, 1)
    }

    func testParseWithState() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "Counter",
            "props": [],
            "state": [
                { "name": "count", "type": "number", "initial": 0 }
            ],
            "effects": [],
            "root": { "type": "View", "props": {}, "children": [] },
            "styles": {},
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        XCTAssertEqual(ir.state.count, 1)
        XCTAssertEqual(ir.state[0].name, "count")
        XCTAssertEqual(ir.state[0].initial, .int(0))
    }

    func testParseWithStyles() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "Styled",
            "props": [],
            "state": [],
            "effects": [],
            "root": { "type": "View", "props": {}, "children": [] },
            "styles": {
                "card": { "padding": 16, "backgroundColor": "#fff" }
            },
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        XCTAssertEqual(ir.styles.count, 1)
        XCTAssertNotNil(ir.styles["card"])
        XCTAssertEqual(ir.styles["card"]?["padding"], .int(16))
    }

    func testParseInvalidJSON() {
        XCTAssertThrowsError(try IRParser.parse(json: "not json")) { error in
            XCTAssertTrue(error is IRParserError)
        }
    }

    func testParseUnsupportedVersion() {
        let json = """
        {
            "version": "2.0",
            "type": "component",
            "name": "Test",
            "props": [],
            "state": [],
            "effects": [],
            "root": { "type": "View", "props": {}, "children": [] },
            "styles": {},
            "bindings": {}
        }
        """
        XCTAssertThrowsError(try IRParser.parse(json: json)) { error in
            if case IRParserError.unsupportedVersion(let v) = error {
                XCTAssertEqual(v, "2.0")
            } else {
                XCTFail("Expected unsupportedVersion error")
            }
        }
    }

    func testParseWithBindings() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "Bound",
            "props": [{"name": "title", "type": "string"}],
            "state": [],
            "effects": [],
            "root": { "type": "View", "props": {}, "children": [] },
            "styles": {},
            "bindings": {
                "title": { "source": "props", "key": "title" }
            }
        }
        """
        let ir = try IRParser.parse(json: json)
        XCTAssertEqual(ir.props.count, 1)
        XCTAssertEqual(ir.props[0].name, "title")
        XCTAssertEqual(ir.props[0].type, .string)
        XCTAssertEqual(ir.bindings.count, 1)
        XCTAssertEqual(ir.bindings["title"]?.source, .props)
    }

    func testParseWithEffects() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "Effectful",
            "props": [],
            "state": [{"name": "data", "type": "object", "initial": null}],
            "effects": [
                {
                    "trigger": ["props.city"],
                    "action": { "type": "httpGet", "url": "/weather" }
                }
            ],
            "root": { "type": "View", "props": {}, "children": [] },
            "styles": {},
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        XCTAssertEqual(ir.effects.count, 1)
        XCTAssertEqual(ir.effects[0].trigger, ["props.city"])
        XCTAssertEqual(ir.effects[0].action.type, .httpGet)
    }

    func testParseWithCondition() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "Conditional",
            "props": [],
            "state": [],
            "effects": [],
            "root": {
                "type": "View",
                "props": {},
                "children": [
                    {
                        "type": "Text",
                        "props": {},
                        "children": ["visible"],
                        "condition": { "type": "binding", "value": "showText" }
                    }
                ]
            },
            "styles": {},
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        if case .node(let textNode) = ir.root.children[0] {
            XCTAssertNotNil(textNode.condition)
            XCTAssertEqual(textNode.condition?.type, .binding)
        } else {
            XCTFail("Expected node child")
        }
    }

    func testParseWithLoop() throws {
        let json = """
        {
            "version": "1.0",
            "type": "component",
            "name": "List",
            "props": [],
            "state": [],
            "effects": [],
            "root": {
                "type": "View",
                "props": {},
                "children": [
                    {
                        "type": "Text",
                        "props": {},
                        "children": ["item"],
                        "loop": {
                            "source": { "type": "binding", "value": "items" },
                            "item": "item",
                            "index": "i",
                            "key": "id"
                        }
                    }
                ]
            },
            "styles": {},
            "bindings": {}
        }
        """
        let ir = try IRParser.parse(json: json)
        if case .node(let textNode) = ir.root.children[0] {
            XCTAssertNotNil(textNode.loop)
            XCTAssertEqual(textNode.loop?.item, "item")
            XCTAssertEqual(textNode.loop?.index, "i")
        } else {
            XCTFail("Expected node child")
        }
    }
}

final class IRValueTests: XCTestCase {
    func testStringValue() {
        let v = IRValue.string("hello")
        XCTAssertEqual(v.stringValue, "hello")
        XCTAssertNil(v.intValue)
    }

    func testIntValue() {
        let v = IRValue.int(42)
        XCTAssertEqual(v.intValue, 42)
        XCTAssertEqual(v.doubleValue, 42.0)
    }

    func testDoubleValue() {
        let v = IRValue.double(3.14)
        XCTAssertEqual(v.doubleValue, 3.14)
    }

    func testBoolValue() {
        let v = IRValue.bool(true)
        XCTAssertEqual(v.boolValue, true)
    }

    func testNullValue() {
        let v = IRValue.null
        XCTAssertTrue(v.isNull)
        XCTAssertNil(v.stringValue)
    }

    func testArrayValue() {
        let v = IRValue.array([.int(1), .int(2)])
        XCTAssertEqual(v.arrayValue?.count, 2)
    }

    func testObjectValue() {
        let v = IRValue.object(["key": .string("val")])
        XCTAssertEqual(v.objectValue?["key"]?.stringValue, "val")
    }

    func testEquality() {
        XCTAssertEqual(IRValue.string("a"), IRValue.string("a"))
        XCTAssertNotEqual(IRValue.string("a"), IRValue.string("b"))
        XCTAssertEqual(IRValue.int(1), IRValue.int(1))
        XCTAssertNotEqual(IRValue.int(1), IRValue.double(1.0))
    }

    func testCodable() throws {
        let original = IRValue.object([
            "name": .string("test"),
            "count": .int(5),
            "active": .bool(true),
            "items": .array([.int(1), .int(2)])
        ])
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(IRValue.self, from: data)
        XCTAssertEqual(original, decoded)
    }
}

final class RenderContextTests: XCTestCase {
    func testResolveFromState() {
        let store = RenderStateStore(initial: ["count": .int(5)])
        let ctx = RenderContext(state: store)
        XCTAssertEqual(ctx.resolve("count"), .int(5))
    }

    func testResolveFromProps() {
        let ctx = RenderContext(props: ["name": .string("test")])
        XCTAssertEqual(ctx.resolve("name"), .string("test"))
    }

    func testResolveFromLoopVars() {
        let ctx = RenderContext(loopVars: ["item": .string("hello")])
        XCTAssertEqual(ctx.resolve("item"), .string("hello"))
    }

    func testResolvePrecedence() {
        // Loop vars > state > props
        let store = RenderStateStore(initial: ["x": .int(2)])
        let ctx = RenderContext(
            props: ["x": .int(1)],
            state: store,
            loopVars: ["x": .int(3)]
        )
        XCTAssertEqual(ctx.resolve("x"), .int(3))
    }

    func testLoopContext() {
        let ctx = RenderContext()
        let childCtx = ctx.loopContext(item: .string("apple"), index: 0, itemName: "item", indexName: "i")
        XCTAssertEqual(childCtx.resolve("item"), .string("apple"))
        XCTAssertEqual(childCtx.resolve("i"), .int(0))
    }

    func testStateStore() {
        let store = RenderStateStore(initial: ["a": .int(1)])
        XCTAssertEqual(store.get("a"), .int(1))
        store.set("a", value: .int(2))
        XCTAssertEqual(store.get("a"), .int(2))
        XCTAssertEqual(store.snapshot()["a"], .int(2))
    }

    func testStateStoreFromDefinitions() {
        let defs = [
            StateDefinition(name: "count", type: .number, initial: .int(0)),
            StateDefinition(name: "name", type: .string, initial: .string("test"))
        ]
        let store = RenderStateStore.fromDefinitions(defs)
        XCTAssertEqual(store.get("count"), .int(0))
        XCTAssertEqual(store.get("name"), .string("test"))
    }

    func testEventHandlerRegistry() {
        let registry = EventHandlerRegistry()
        var fired = false
        registry.register("tap") { _ in fired = true }
        registry.fire("tap")
        XCTAssertTrue(fired)
    }

    func testEventHandlerCatchAll() {
        let registry = EventHandlerRegistry()
        var caught = false
        registry.catchAll = { _ in caught = true }
        registry.fire("unknown")
        XCTAssertTrue(caught)
    }
}

final class TemplateResolutionTests: XCTestCase {
    func testResolveStateTemplate() {
        let store = RenderStateStore(initial: ["temp": .int(25)])
        let ctx = RenderContext(state: store)
        let result = FlexViewBuilder.resolveTemplateString("{{state.temp}}°C", context: ctx)
        XCTAssertEqual(result, "25°C")
    }

    func testResolvePropsTemplate() {
        let ctx = RenderContext(props: ["city": .string("Beijing")])
        let result = FlexViewBuilder.resolveTemplateString("City: {{props.city}}", context: ctx)
        XCTAssertEqual(result, "City: Beijing")
    }

    func testResolveMultipleTemplates() {
        let store = RenderStateStore(initial: ["temp": .int(25)])
        let ctx = RenderContext(props: ["city": .string("Beijing")], state: store)
        let result = FlexViewBuilder.resolveTemplateString("{{props.city}}: {{state.temp}}°C", context: ctx)
        XCTAssertEqual(result, "Beijing: 25°C")
    }

    func testResolveUnknownTemplate() {
        let ctx = RenderContext()
        let result = FlexViewBuilder.resolveTemplateString("{{unknown}}", context: ctx)
        XCTAssertEqual(result, "{{unknown}}")
    }

    func testResolveNoTemplate() {
        let ctx = RenderContext()
        let result = FlexViewBuilder.resolveTemplateString("plain text", context: ctx)
        XCTAssertEqual(result, "plain text")
    }
}

final class ExpressionEvaluationTests: XCTestCase {
    func testEvaluateLiteral() {
        let ctx = RenderContext()
        let expr = Expression(type: .literal, value: .int(42))
        let result = FlexViewBuilder.evaluateExpression(expr, context: ctx)
        XCTAssertEqual(result, .int(42))
    }

    func testEvaluateBinding() {
        let store = RenderStateStore(initial: ["x": .int(10)])
        let ctx = RenderContext(state: store)
        let expr = Expression(type: .binding, value: .string("x"))
        let result = FlexViewBuilder.evaluateExpression(expr, context: ctx)
        XCTAssertEqual(result, .int(10))
    }

    func testEvaluateConditionTrue() {
        let ctx = RenderContext()
        let expr = Expression(type: .literal, value: .bool(true))
        XCTAssertTrue(FlexViewBuilder.evaluateCondition(expr, context: ctx))
    }

    func testEvaluateConditionFalse() {
        let ctx = RenderContext()
        let expr = Expression(type: .literal, value: .bool(false))
        XCTAssertFalse(FlexViewBuilder.evaluateCondition(expr, context: ctx))
    }

    func testEvaluateConditionNonEmptyString() {
        let ctx = RenderContext()
        let expr = Expression(type: .literal, value: .string("hello"))
        XCTAssertTrue(FlexViewBuilder.evaluateCondition(expr, context: ctx))
    }

    func testEvaluateConditionEmptyString() {
        let ctx = RenderContext()
        let expr = Expression(type: .literal, value: .string(""))
        XCTAssertFalse(FlexViewBuilder.evaluateCondition(expr, context: ctx))
    }
}

final class ColorParsingTests: XCTestCase {
    func testParseHex6() {
        // Just verify it doesn't crash - Color comparison is not straightforward
        let _ = parseSwiftUIColor("#FF0000")
        let _ = parseSwiftUIColor("00FF00")
        let _ = parseSwiftUIColor("#0000FF")
    }

    func testParseHex3() {
        let _ = parseSwiftUIColor("#F00")
        let _ = parseSwiftUIColor("0F0")
    }
}
