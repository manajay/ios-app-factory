// IntegrationTests.swift
// End-to-end integration tests for AgentDebugKit

import XCTest
@testable import AgentDebugKit

final class IntegrationTests: XCTestCase {
    
    var server: MCPServer!
    var httpServer: HTTPServer!
    let testPort: UInt16 = 50097
    
    override func setUp() {
        super.setUp()
        server = MCPServer()
        
        // Register built-in tools
        server.registerTool(MockAppStatusTool())
        server.registerTool(MockAppMemoryTool())
        server.registerTool(MockViewHierarchyTool())
        
        // Register built-in resources
        server.registerResource(MockAppInfoResource())
        
        // Start HTTP server
        httpServer = HTTPServer(port: testPort) { [weak self] request in
            return self?.server.handleRequest(request) ?? HTTPResponse.error(500, "Server not initialized")
        }
        
        try? httpServer.start()
        Thread.sleep(forTimeInterval: 0.1)
    }
    
    override func tearDown() {
        httpServer.stop()
        super.tearDown()
    }
    
    // MARK: - Full Protocol Flow Tests
    
    func testFullProtocolFlow() throws {
        // 1. Initialize
        let initRequest = createMCPRequest(method: "initialize", params: [
            "protocolVersion": "2024-11-05",
            "capabilities": [:],
            "clientInfo": ["name": "test-client", "version": "1.0.0"]
        ])
        
        let initResponse = try sendRequest(initRequest)
        XCTAssertEqual(initResponse["jsonrpc"] as? String, "2.0")
        
        let initResult = initResponse["result"] as? [String: Any]
        XCTAssertNotNil(initResult)
        XCTAssertEqual(initResult?["protocolVersion"] as? String, "2024-11-05")
        
        // 2. List tools
        let listToolsRequest = createMCPRequest(method: "tools/list")
        let listToolsResponse = try sendRequest(listToolsRequest)
        
        let listToolsResult = listToolsResponse["result"] as? [String: Any]
        let tools = listToolsResult?["tools"] as? [[String: Any]]
        XCTAssertNotNil(tools)
        XCTAssertGreaterThanOrEqual(tools?.count ?? 0, 3)
        
        // 3. Call a tool
        let callToolRequest = createMCPRequest(method: "tools/call", params: [
            "name": "app_status"
        ])
        let callToolResponse = try sendRequest(callToolRequest)
        
        let callToolResult = callToolResponse["result"] as? [String: Any]
        let content = callToolResult?["content"] as? [[String: Any]]
        XCTAssertNotNil(content)
        XCTAssertEqual(content?.first?["type"] as? String, "text")
        
        // 4. List resources
        let listResourcesRequest = createMCPRequest(method: "resources/list")
        let listResourcesResponse = try sendRequest(listResourcesRequest)
        
        let listResourcesResult = listResourcesResponse["result"] as? [String: Any]
        let resources = listResourcesResult?["resources"] as? [[String: Any]]
        XCTAssertNotNil(resources)
        XCTAssertGreaterThanOrEqual(resources?.count ?? 0, 1)
        
        // 5. Read a resource
        let readResourceRequest = createMCPRequest(method: "resources/read", params: [
            "uri": "app://info"
        ])
        let readResourceResponse = try sendRequest(readResourceRequest)
        
        let readResourceResult = readResourceResponse["result"] as? [String: Any]
        let contents = readResourceResult?["contents"] as? [[String: Any]]
        XCTAssertNotNil(contents)
        XCTAssertEqual(contents?.first?["uri"] as? String, "app://info")
    }
    
    // MARK: - Tool Integration Tests
    
    func testAppStatusTool() throws {
        let request = createMCPRequest(method: "tools/call", params: [
            "name": "app_status"
        ])
        
        let response = try sendRequest(request)
        let result = response["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        
        XCTAssertNotNil(content)
        let text = content?.first?["text"] as? String
        XCTAssertNotNil(text)
        
        // Parse the JSON in the text
        guard let data = text?.data(using: .utf8),
              let status = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Failed to parse status JSON")
            return
        }
        
        // Should have some expected fields
        XCTAssertNotNil(status["applicationState"] ?? status["processName"])
    }
    
    func testAppMemoryTool() throws {
        let request = createMCPRequest(method: "tools/call", params: [
            "name": "app_memory"
        ])
        
        let response = try sendRequest(request)
        let result = response["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        
        XCTAssertNotNil(content)
        let text = content?.first?["text"] as? String
        XCTAssertNotNil(text)
        
        // Parse the JSON
        guard let data = text?.data(using: .utf8),
              let memory = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Failed to parse memory JSON")
            return
        }
        
        // Should have memory info
        XCTAssertNotNil(memory["physical_footprint"] ?? memory["physical_memory"])
    }
    
    func testViewHierarchyTool() throws {
        let request = createMCPRequest(method: "tools/call", params: [
            "name": "view_hierarchy"
        ])
        
        let response = try sendRequest(request)
        let result = response["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        
        XCTAssertNotNil(content)
    }
    
    // MARK: - Resource Integration Tests
    
    func testAppInfoResource() throws {
        let request = createMCPRequest(method: "resources/read", params: [
            "uri": "app://info"
        ])
        
        let response = try sendRequest(request)
        let result = response["result"] as? [String: Any]
        let contents = result?["contents"] as? [[String: Any]]
        
        XCTAssertNotNil(contents)
        let text = contents?.first?["text"] as? String
        XCTAssertNotNil(text)
        
        // Parse the JSON
        guard let data = text?.data(using: .utf8),
              let info = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Failed to parse info JSON")
            return
        }
        
        // Should have app info
        XCTAssertNotNil(info["bundleIdentifier"] ?? info["processName"])
    }
    
    // MARK: - Error Handling Tests
    
    func testInvalidToolName() throws {
        let request = createMCPRequest(method: "tools/call", params: [
            "name": "nonexistent_tool"
        ])
        
        let response = try sendRequest(request)
        let result = response["result"] as? [String: Any]
        
        XCTAssertEqual(result?["isError"] as? Bool, true)
    }
    
    func testInvalidResourceURI() throws {
        let request = createMCPRequest(method: "resources/read", params: [
            "uri": "nonexistent://resource"
        ])
        
        let response = try sendRequest(request)
        let error = response["error"] as? [String: Any]
        
        XCTAssertEqual(error?["code"] as? Int, -32002)
    }
    
    // MARK: - Helpers
    
    private func createMCPRequest(method: String, params: [String: Any]? = nil) -> [String: Any] {
        var request: [String: Any] = [
            "jsonrpc": "2.0",
            "id": Int.random(in: 1...10000),
            "method": method
        ]
        
        if let params = params {
            request["params"] = params
        }
        
        return request
    }
    
    private func sendRequest(_ request: [String: Any]) throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: request)
        
        let url = URL(string: "http://127.0.0.1:\(testPort)/")!
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.httpBody = data
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let expectation = XCTestExpectation(description: "HTTP request")
        var responseData: Data?
        var responseError: Error?
        
        let task = URLSession.shared.dataTask(with: urlRequest) { data, response, error in
            responseData = data
            responseError = error
            expectation.fulfill()
        }
        
        task.resume()
        wait(for: [expectation], timeout: 5.0)
        
        if let error = responseError {
            throw error
        }
        
        guard let data = responseData,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "IntegrationTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to parse response"])
        }
        
        return json
    }
}

// MARK: - Mock Tools for Testing

private class MockAppStatusTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "app_status",
            description: "Get app status",
            inputSchema: MCPInputSchema()
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let status: [String: Any] = [
            "applicationState": "active",
            "processName": "TestApp"
        ]
        let data = try! JSONSerialization.data(withJSONObject: status)
        let text = String(data: data, encoding: .utf8)!
        return MCPToolResult(content: [.text(text)])
    }
}

private class MockAppMemoryTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "app_memory",
            description: "Get app memory",
            inputSchema: MCPInputSchema()
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let memory: [String: Any] = [
            "physical_footprint": "50 MB",
            "physical_memory": "4 GB"
        ]
        let data = try! JSONSerialization.data(withJSONObject: memory)
        let text = String(data: data, encoding: .utf8)!
        return MCPToolResult(content: [.text(text)])
    }
}

private class MockViewHierarchyTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "view_hierarchy",
            description: "Get view hierarchy",
            inputSchema: MCPInputSchema()
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        return MCPToolResult(content: [.text("[]")])
    }
}

private class MockAppInfoResource: MCPResourceHandler {
    var definition: MCPResource {
        MCPResource(
            uri: "app://info",
            name: "App Info",
            mimeType: "application/json"
        )
    }
    
    var subscribable: Bool { false }
    
    func read() -> MCPResourceContent? {
        let info: [String: Any] = [
            "bundleIdentifier": "com.test.app",
            "processName": "TestApp"
        ]
        let data = try! JSONSerialization.data(withJSONObject: info)
        let text = String(data: data, encoding: .utf8)!
        
        return MCPResourceContent(
            uri: definition.uri,
            mimeType: "application/json",
            text: text
        )
    }
}
