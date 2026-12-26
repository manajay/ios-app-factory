// MCPServer.swift
// Core MCP Server implementation

import Foundation

/// MCP Server - handles JSON-RPC 2.0 protocol
public final class MCPServer {
    
    private let toolRegistry: MCPToolRegistry
    private let resourceRegistry: MCPResourceRegistry
    private let serverInfo: MCPServerInfo
    private let capabilities: MCPServerCapabilities
    
    public init(
        serverInfo: MCPServerInfo = MCPServerInfo(name: "AgentDebugKit", version: "1.0.0"),
        capabilities: MCPServerCapabilities? = nil,
        toolRegistry: MCPToolRegistry = MCPToolRegistry(),
        resourceRegistry: MCPResourceRegistry = MCPResourceRegistry()
    ) {
        self.serverInfo = serverInfo
        self.toolRegistry = toolRegistry
        self.resourceRegistry = resourceRegistry
        
        // Default capabilities
        self.capabilities = capabilities ?? MCPServerCapabilities(
            tools: .init(listChanged: true),
            resources: .init(subscribe: true, listChanged: true)
        )
    }
    
    /// Handle HTTP request
    public func handleRequest(_ request: HTTPRequest) -> HTTPResponse {
        // CORS headers for browser access
        var headers = [
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Methods": "POST, OPTIONS",
            "Access-Control-Allow-Headers": "Content-Type"
        ]
        
        // Handle OPTIONS preflight
        if request.method == "OPTIONS" {
            return HTTPResponse(statusCode: 204, headers: headers)
        }
        
        // Only accept POST
        guard request.method == "POST" else {
            return HTTPResponse.error(405, "Method not allowed")
        }
        
        // Parse JSON-RPC request
        guard let body = request.body,
              let rpcRequest = try? JSONDecoder().decode(MCPRequest.self, from: body) else {
            let error = MCPError(code: .parseError, message: "Invalid JSON-RPC request")
            return HTTPResponse(statusCode: 400, headers: headers, body: try? JSONEncoder().encode(MCPResponse(id: nil, error: error)))
        }
        
        // Handle the request
        let response = handleRPC(rpcRequest)
        
        // Encode response
        headers["Content-Type"] = "application/json"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        
        return HTTPResponse(
            statusCode: 200,
            headers: headers,
            body: try? encoder.encode(response)
        )
    }
    
    /// Handle JSON-RPC request
    private func handleRPC(_ request: MCPRequest) -> MCPResponse {
        let id = request.id
        
        switch request.method {
        case "initialize":
            return handleInitialize(id: id, params: request.params)
            
        case "tools/list":
            return handleListTools(id: id)
            
        case "tools/call":
            return handleToolCall(id: id, params: request.params)
            
        case "resources/list":
            return handleListResources(id: id)
            
        case "resources/read":
            return handleReadResource(id: id, params: request.params)
            
        case "ping":
            return MCPResponse(id: id, result: .value(.dictionary([:])))
            
        default:
            let error = MCPError(code: .methodNotFound, message: "Method not found: \(request.method)")
            return MCPResponse(id: id, error: error)
        }
    }
    
    // MARK: - Method Handlers
    
    private func handleInitialize(id: MCPId?, params: MCPParams?) -> MCPResponse {
        let result = MCPInitializeResult(
            protocolVersion: "2024-11-05",
            capabilities: capabilities,
            serverInfo: serverInfo
        )
        return MCPResponse(id: id, result: .initializeResult(result))
    }
    
    private func handleListTools(id: MCPId?) -> MCPResponse {
        let result = MCPListToolsResult(tools: toolRegistry.listTools())
        return MCPResponse(id: id, result: .listToolsResult(result))
    }
    
    private func handleToolCall(id: MCPId?, params: MCPParams?) -> MCPResponse {
        guard case .dictionary(let dict) = params,
              let name = dict["name"]?.stringValue else {
            let error = MCPError(code: .invalidParams, message: "Missing 'name' parameter")
            return MCPResponse(id: id, error: error)
        }
        
        let arguments: [String: MCPValue]?
        if case .dictionary(let args) = dict["arguments"] {
            arguments = args
        } else {
            arguments = nil
        }
        
        let result = toolRegistry.execute(name: name, arguments: arguments)
        return MCPResponse(id: id, result: .toolResult(result))
    }
    
    private func handleListResources(id: MCPId?) -> MCPResponse {
        let result = MCPListResourcesResult(resources: resourceRegistry.listResources())
        return MCPResponse(id: id, result: .listResourcesResult(result))
    }
    
    private func handleReadResource(id: MCPId?, params: MCPParams?) -> MCPResponse {
        guard case .dictionary(let dict) = params,
              let uri = dict["uri"]?.stringValue else {
            let error = MCPError(code: .invalidParams, message: "Missing 'uri' parameter")
            return MCPResponse(id: id, error: error)
        }
        
        guard let content = resourceRegistry.read(uri: uri) else {
            let error = MCPError(code: .resourceNotFound, message: "Resource not found: \(uri)")
            return MCPResponse(id: id, error: error)
        }
        
        let result = MCPReadResourceResult(contents: [content])
        return MCPResponse(id: id, result: .readResourceResult(result))
    }
    
    // MARK: - Public API
    
    /// Register a tool
    public func registerTool(_ handler: MCPToolHandler) {
        toolRegistry.register(handler)
    }
    
    /// Register a resource
    public func registerResource(_ handler: MCPResourceHandler) {
        resourceRegistry.register(handler)
    }
    
    /// Get tool registry
    public var tools: MCPToolRegistry {
        return toolRegistry
    }
    
    /// Get resource registry
    public var resources: MCPResourceRegistry {
        return resourceRegistry
    }
}
