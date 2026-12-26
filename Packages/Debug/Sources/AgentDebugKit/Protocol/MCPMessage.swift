// MCPMessage.swift
// MCP Protocol Message Definitions (JSON-RPC 2.0)
//
// Reference: https://spec.modelcontextprotocol.io/

import Foundation

// MARK: - JSON-RPC Base Messages

/// JSON-RPC 2.0 Request
public struct MCPRequest: Codable {
    public let jsonrpc: String  // Always "2.0"
    public let id: MCPId?       // null for notifications
    public let method: String
    public let params: MCPParams?
    
    public init(id: MCPId? = nil, method: String, params: MCPParams? = nil) {
        self.jsonrpc = "2.0"
        self.id = id
        self.method = method
        self.params = params
    }
}

/// JSON-RPC 2.0 Response
public struct MCPResponse: Codable {
    public let jsonrpc: String
    public let id: MCPId?
    public let result: MCPResult?
    public let error: MCPError?
    
    public init(id: MCPId?, result: MCPResult) {
        self.jsonrpc = "2.0"
        self.id = id
        self.result = result
        self.error = nil
    }
    
    public init(id: MCPId?, error: MCPError) {
        self.jsonrpc = "2.0"
        self.id = id
        self.result = nil
        self.error = error
    }
}

/// JSON-RPC 2.0 Notification (no id, no response expected)
public struct MCPNotification: Codable {
    public let jsonrpc: String
    public let method: String
    public let params: MCPParams?
    
    public init(method: String, params: MCPParams? = nil) {
        self.jsonrpc = "2.0"
        self.method = method
        self.params = params
    }
}

// MARK: - ID Types

/// Request ID can be string or number
public enum MCPId: Codable, Equatable, Hashable {
    case string(String)
    case number(Int)
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let number = try? container.decode(Int.self) {
            self = .number(number)
        } else {
            throw DecodingError.typeMismatch(MCPId.self, .init(codingPath: decoder.codingPath, debugDescription: "Expected String or Int"))
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .number(let value):
            try container.encode(value)
        }
    }
}

// MARK: - Params Types

/// Flexible params container
public enum MCPParams: Codable {
    case dictionary([String: MCPValue])
    case array([MCPValue])
    case none
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: MCPValue].self) {
            self = .dictionary(dict)
        } else if let array = try? container.decode([MCPValue].self) {
            self = .array(array)
        } else if container.decodeNil() {
            self = .none
        } else {
            throw DecodingError.typeMismatch(MCPParams.self, .init(codingPath: decoder.codingPath, debugDescription: "Expected dictionary or array"))
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .dictionary(let dict):
            try container.encode(dict)
        case .array(let array):
            try container.encode(array)
        case .none:
            try container.encodeNil()
        }
    }
    
    public subscript(key: String) -> MCPValue? {
        guard case .dictionary(let dict) = self else { return nil }
        return dict[key]
    }
}

/// Flexible value type for MCP
public enum MCPValue: Codable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case dictionary([String: MCPValue])
    case array([MCPValue])
    case null
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let int = try? container.decode(Int.self) {
            self = .int(int)
        } else if let double = try? container.decode(Double.self) {
            self = .double(double)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([MCPValue].self) {
            self = .array(array)
        } else if let dict = try? container.decode([String: MCPValue].self) {
            self = .dictionary(dict)
        } else {
            throw DecodingError.typeMismatch(MCPValue.self, .init(codingPath: decoder.codingPath, debugDescription: "Unsupported value type"))
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .dictionary(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
    
    // Convenience accessors
    public var stringValue: String? {
        if case .string(let v) = self { return v }
        return nil
    }
    
    public var intValue: Int? {
        if case .int(let v) = self { return v }
        return nil
    }
    
    public var boolValue: Bool? {
        if case .bool(let v) = self { return v }
        return nil
    }
    
    public var dictionaryValue: [String: MCPValue]? {
        if case .dictionary(let v) = self { return v }
        return nil
    }
    
    public var doubleValue: Double? {
        if case .double(let v) = self { return v }
        if case .int(let v) = self { return Double(v) }
        return nil
    }
}

// MARK: - Result Types

/// Generic result wrapper
public enum MCPResult: Codable {
    case value(MCPValue)
    case toolResult(MCPToolResult)
    case initializeResult(MCPInitializeResult)
    case listToolsResult(MCPListToolsResult)
    case listResourcesResult(MCPListResourcesResult)
    case readResourceResult(MCPReadResourceResult)
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        // Try specific types first, fall back to generic value
        if let result = try? container.decode(MCPToolResult.self) {
            self = .toolResult(result)
        } else if let result = try? container.decode(MCPInitializeResult.self) {
            self = .initializeResult(result)
        } else if let result = try? container.decode(MCPListToolsResult.self) {
            self = .listToolsResult(result)
        } else if let result = try? container.decode(MCPListResourcesResult.self) {
            self = .listResourcesResult(result)
        } else if let result = try? container.decode(MCPReadResourceResult.self) {
            self = .readResourceResult(result)
        } else if let value = try? container.decode(MCPValue.self) {
            self = .value(value)
        } else {
            throw DecodingError.typeMismatch(MCPResult.self, .init(codingPath: decoder.codingPath, debugDescription: "Unknown result type"))
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .value(let v): try container.encode(v)
        case .toolResult(let r): try container.encode(r)
        case .initializeResult(let r): try container.encode(r)
        case .listToolsResult(let r): try container.encode(r)
        case .listResourcesResult(let r): try container.encode(r)
        case .readResourceResult(let r): try container.encode(r)
        }
    }
}

// MARK: - MCP Error

/// Standard MCP error codes
public enum MCPErrorCode: Int, Codable {
    // JSON-RPC standard errors
    case parseError = -32700
    case invalidRequest = -32600
    case methodNotFound = -32601
    case invalidParams = -32602
    case internalError = -32603
    
    // MCP specific errors
    case resourceNotFound = -32002
    case toolNotFound = -32003
    case permissionDenied = -32001
}

public struct MCPError: Codable, Error {
    public let code: Int
    public let message: String
    public let data: MCPValue?
    
    public init(code: MCPErrorCode, message: String, data: MCPValue? = nil) {
        self.code = code.rawValue
        self.message = message
        self.data = data
    }
    
    public init(code: Int, message: String, data: MCPValue? = nil) {
        self.code = code
        self.message = message
        self.data = data
    }
}
