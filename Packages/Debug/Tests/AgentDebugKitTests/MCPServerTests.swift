// MCPServerTests.swift
// Tests for MCP Server protocol handling

import XCTest
@testable import AgentDebugKit

final class MCPServerTests: XCTestCase {
    
    var server: MCPServer!
    
    override func setUp() {
        super.setUp()
        server = MCPServer()
    }
    
    // MARK: - Initialize Tests
    
    func testInitializeRequest() {
        let request = MCPRequest(
            id: .number(1),
            method: "initialize",
            params: .dictionary([
                "protocolVersion": .string("2024-11-05"),
                "capabilities": .dictionary([:]),
                "clientInfo": .dictionary([
                    "name": .string("test-client"),
                    "version": .string("1.0.0")
                ])
            ])
        )
        
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        XCTAssertEqual(json["jsonrpc"] as? String, "2.0")
        XCTAssertEqual(json["id"] as? Int, 1)
        
        let result = json["result"] as? [String: Any]
        XCTAssertNotNil(result)
        XCTAssertEqual(result?["protocolVersion"] as? String, "2024-11-05")
        
        let serverInfo = result?["serverInfo"] as? [String: Any]
        XCTAssertEqual(serverInfo?["name"] as? String, "AgentDebugKit")
    }
    
    // MARK: - Tools List Tests
    
    func testListTools() {
        // Register a test tool
        let testTool = TestTool()
        server.registerTool(testTool)
        
        let request = MCPRequest(id: .number(2), method: "tools/list")
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        let result = json["result"] as? [String: Any]
        let tools = result?["tools"] as? [[String: Any]]
        
        XCTAssertNotNil(tools)
        XCTAssertEqual(tools?.count, 1)
        XCTAssertEqual(tools?.first?["name"] as? String, "test_tool")
    }
    
    // MARK: - Tool Call Tests
    
    func testToolCall() {
        let testTool = TestTool()
        server.registerTool(testTool)
        
        let request = MCPRequest(
            id: .number(3),
            method: "tools/call",
            params: .dictionary([
                "name": .string("test_tool"),
                "arguments": .dictionary([
                    "message": .string("hello")
                ])
            ])
        )
        
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        let result = json["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        
        XCTAssertNotNil(content)
        XCTAssertEqual(content?.first?["type"] as? String, "text")
        XCTAssertTrue((content?.first?["text"] as? String)?.contains("hello") ?? false)
    }
    
    func testToolCallNotFound() {
        let request = MCPRequest(
            id: .number(4),
            method: "tools/call",
            params: .dictionary([
                "name": .string("nonexistent_tool")
            ])
        )
        
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        let result = json["result"] as? [String: Any]
        XCTAssertEqual(result?["isError"] as? Bool, true)
    }
    
    // MARK: - Resources Tests
    
    func testListResources() {
        let testResource = TestResource()
        server.registerResource(testResource)
        
        let request = MCPRequest(id: .number(5), method: "resources/list")
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        let result = json["result"] as? [String: Any]
        let resources = result?["resources"] as? [[String: Any]]
        
        XCTAssertNotNil(resources)
        XCTAssertEqual(resources?.count, 1)
        XCTAssertEqual(resources?.first?["uri"] as? String, "test://resource")
    }
    
    func testReadResource() {
        let testResource = TestResource()
        server.registerResource(testResource)
        
        let request = MCPRequest(
            id: .number(6),
            method: "resources/read",
            params: .dictionary([
                "uri": .string("test://resource")
            ])
        )
        
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        let result = json["result"] as? [String: Any]
        let contents = result?["contents"] as? [[String: Any]]
        
        XCTAssertNotNil(contents)
        XCTAssertEqual(contents?.first?["uri"] as? String, "test://resource")
        XCTAssertEqual(contents?.first?["text"] as? String, "test content")
    }
    
    func testReadResourceNotFound() {
        let request = MCPRequest(
            id: .number(7),
            method: "resources/read",
            params: .dictionary([
                "uri": .string("nonexistent://resource")
            ])
        )
        
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        let json = parseJSON(response)
        let error = json["error"] as? [String: Any]
        XCTAssertEqual(error?["code"] as? Int, -32002)
    }
    
    // MARK: - Ping Tests
    
    func testPing() {
        let request = MCPRequest(id: .number(8), method: "ping")
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        XCTAssertEqual(response.statusCode, 200)
        
        let json = parseJSON(response)
        XCTAssertNotNil(json["result"])
    }
    
    // MARK: - Error Handling Tests
    
    func testMethodNotFound() {
        let request = MCPRequest(id: .number(9), method: "unknown/method")
        let httpRequest = createHTTPRequest(request)
        let response = server.handleRequest(httpRequest)
        
        let json = parseJSON(response)
        let error = json["error"] as? [String: Any]
        XCTAssertEqual(error?["code"] as? Int, -32601)
    }
    
    func testInvalidJSON() {
        let invalidData = "not json".data(using: .utf8)!
        let httpRequest = HTTPRequest(
            method: "POST",
            path: "/",
            headers: ["Content-Type": "application/json"],
            body: invalidData
        )
        
        let response = server.handleRequest(httpRequest)
        XCTAssertEqual(response.statusCode, 400)
    }
    
    func testMethodNotAllowed() {
        let httpRequest = HTTPRequest(
            method: "GET",
            path: "/",
            headers: [:],
            body: nil
        )
        
        let response = server.handleRequest(httpRequest)
        XCTAssertEqual(response.statusCode, 405)
    }
    
    // MARK: - Helpers
    
    private func createHTTPRequest(_ request: MCPRequest) -> HTTPRequest {
        let data = try! JSONEncoder().encode(request)
        return HTTPRequest(
            method: "POST",
            path: "/",
            headers: ["Content-Type": "application/json"],
            body: data
        )
    }
    
    private func parseJSON(_ response: HTTPResponse) -> [String: Any] {
        guard let data = response.body else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }
}

// MARK: - Test Helpers

private class TestTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "test_tool",
            description: "A test tool",
            inputSchema: MCPInputSchema(
                properties: [
                    "message": MCPPropertySchema(type: "string", description: "A message")
                ],
                required: ["message"]
            )
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let message = arguments?["message"]?.stringValue ?? "no message"
        return MCPToolResult(content: [.text("Tool executed with: \(message)")])
    }
}

private class TestResource: MCPResourceHandler {
    var definition: MCPResource {
        MCPResource(
            uri: "test://resource",
            name: "Test Resource",
            mimeType: "text/plain"
        )
    }
    
    var subscribable: Bool { false }
    
    func read() -> MCPResourceContent? {
        MCPResourceContent(
            uri: definition.uri,
            mimeType: "text/plain",
            text: "test content"
        )
    }
}
