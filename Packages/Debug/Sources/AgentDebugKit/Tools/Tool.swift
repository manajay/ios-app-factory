// Tool.swift
// MCP Tool Protocol and Registry

import Foundation

/// Protocol for MCP tools
public protocol MCPToolHandler: AnyObject {
    /// Tool definition
    var definition: MCPTool { get }
    
    /// Execute the tool
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult
}

/// Registry for MCP tools
public final class MCPToolRegistry {
    
    private var tools: [String: MCPToolHandler] = [:]
    
    public init() {}
    
    /// Register a tool
    public func register(_ handler: MCPToolHandler) {
        tools[handler.definition.name] = handler
    }
    
    /// Unregister a tool
    public func unregister(name: String) {
        tools.removeValue(forKey: name)
    }
    
    /// Get all registered tools
    public func listTools() -> [MCPTool] {
        return tools.values.map { $0.definition }.sorted { $0.name < $1.name }
    }
    
    /// Execute a tool by name
    public func execute(name: String, arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let handler = tools[name] else {
            return MCPToolResult(
                content: [.text("Tool not found: \(name)")],
                isError: true
            )
        }
        
        do {
            // Validate required arguments
            try validateArguments(handler: handler, arguments: arguments)
            return handler.execute(arguments: arguments)
        } catch {
            return MCPToolResult(
                content: [.text("Error: \(error.localizedDescription)")],
                isError: true
            )
        }
    }
    
    private func validateArguments(handler: MCPToolHandler, arguments: [String: MCPValue]?) throws {
        let schema = handler.definition.inputSchema
        guard let required = schema.required else { return }
        
        let args = arguments ?? [:]
        for key in required {
            if args[key] == nil {
                throw MCPValidationError.missingRequiredArgument(key)
            }
        }
    }
}

/// Validation errors
public enum MCPValidationError: Error, LocalizedError {
    case missingRequiredArgument(String)
    case invalidArgumentType(String, expected: String)
    
    public var errorDescription: String? {
        switch self {
        case .missingRequiredArgument(let name):
            return "Missing required argument: \(name)"
        case .invalidArgumentType(let name, let expected):
            return "Invalid type for argument '\(name)', expected \(expected)"
        }
    }
}
