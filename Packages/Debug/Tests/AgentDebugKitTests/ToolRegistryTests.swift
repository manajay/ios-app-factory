// ToolRegistryTests.swift
// Tests for MCP Tool Registry

import XCTest
@testable import AgentDebugKit

final class ToolRegistryTests: XCTestCase {
    
    var registry: MCPToolRegistry!
    
    override func setUp() {
        super.setUp()
        registry = MCPToolRegistry()
    }
    
    // MARK: - Registration Tests
    
    func testRegisterTool() {
        let tool = MockTool(name: "mock_tool")
        registry.register(tool)
        
        let tools = registry.listTools()
        XCTAssertEqual(tools.count, 1)
        XCTAssertEqual(tools.first?.name, "mock_tool")
    }
    
    func testRegisterMultipleTools() {
        let tool1 = MockTool(name: "tool1")
        let tool2 = MockTool(name: "tool2")
        let tool3 = MockTool(name: "tool3")
        
        registry.register(tool1)
        registry.register(tool2)
        registry.register(tool3)
        
        let tools = registry.listTools()
        XCTAssertEqual(tools.count, 3)
        
        // Should be sorted alphabetically
        XCTAssertEqual(tools[0].name, "tool1")
        XCTAssertEqual(tools[1].name, "tool2")
        XCTAssertEqual(tools[2].name, "tool3")
    }
    
    func testUnregisterTool() {
        let tool = MockTool(name: "mock_tool")
        registry.register(tool)
        
        XCTAssertEqual(registry.listTools().count, 1)
        
        registry.unregister(name: "mock_tool")
        
        XCTAssertEqual(registry.listTools().count, 0)
    }
    
    // MARK: - Execution Tests
    
    func testExecuteTool() {
        let tool = MockTool(name: "mock_tool", result: "success")
        registry.register(tool)
        
        let result = registry.execute(name: "mock_tool", arguments: nil)
        
        XCTAssertEqual(result.content.count, 1)
        if case .text(let text) = result.content.first {
            XCTAssertEqual(text, "success")
        } else {
            XCTFail("Expected text content")
        }
        XCTAssertFalse(result.isError)
    }
    
    func testExecuteToolWithArguments() {
        let tool = EchoTool()
        registry.register(tool)
        
        let result = registry.execute(
            name: "echo",
            arguments: ["message": .string("hello world")]
        )
        
        if case .text(let text) = result.content.first {
            XCTAssertTrue(text.contains("hello world"))
        } else {
            XCTFail("Expected text content")
        }
    }
    
    func testExecuteNonexistentTool() {
        let result = registry.execute(name: "nonexistent", arguments: nil)
        
        XCTAssertTrue(result.isError)
        if case .text(let text) = result.content.first {
            XCTAssertTrue(text.contains("not found"))
        }
    }
    
    // MARK: - Validation Tests
    
    func testRequiredArgumentValidation() {
        let tool = ToolWithRequiredArgs()
        registry.register(tool)
        
        // Missing required argument
        let result = registry.execute(name: "required_tool", arguments: nil)
        
        XCTAssertTrue(result.isError)
        if case .text(let text) = result.content.first {
            XCTAssertTrue(text.contains("Missing required argument"))
        }
    }
    
    func testRequiredArgumentProvided() {
        let tool = ToolWithRequiredArgs()
        registry.register(tool)
        
        let result = registry.execute(
            name: "required_tool",
            arguments: ["name": .string("test")]
        )
        
        XCTAssertFalse(result.isError)
    }
    
    // MARK: - Tool Definition Tests
    
    func testToolDefinition() {
        let tool = MockTool(name: "mock_tool", description: "A mock tool for testing")
        registry.register(tool)
        
        let tools = registry.listTools()
        XCTAssertEqual(tools.first?.name, "mock_tool")
        XCTAssertEqual(tools.first?.description, "A mock tool for testing")
        XCTAssertEqual(tools.first?.inputSchema.type, "object")
    }
}

// MARK: - Mock Tools

private class MockTool: MCPToolHandler {
    let toolName: String
    let toolDescription: String
    let toolResult: String
    
    init(name: String, description: String = "Mock tool", result: String = "mock result") {
        self.toolName = name
        self.toolDescription = description
        self.toolResult = result
    }
    
    var definition: MCPTool {
        MCPTool(
            name: toolName,
            description: toolDescription,
            inputSchema: MCPInputSchema()
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        MCPToolResult(content: [.text(toolResult)])
    }
}

private class EchoTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "echo",
            description: "Echoes the input message",
            inputSchema: MCPInputSchema(
                properties: [
                    "message": MCPPropertySchema(type: "string", description: "Message to echo")
                ]
            )
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let message = arguments?["message"]?.stringValue ?? "no message"
        return MCPToolResult(content: [.text("Echo: \(message)")])
    }
}

private class ToolWithRequiredArgs: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "required_tool",
            description: "Tool with required arguments",
            inputSchema: MCPInputSchema(
                properties: [
                    "name": MCPPropertySchema(type: "string", description: "Name parameter")
                ],
                required: ["name"]
            )
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let name = arguments?["name"]?.stringValue ?? "unknown"
        return MCPToolResult(content: [.text("Hello, \(name)")])
    }
}
