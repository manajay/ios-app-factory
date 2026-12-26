// MCPTypes.swift
// MCP Protocol Types - Tool, Resource, Prompt definitions
//
// Reference: https://spec.modelcontextprotocol.io/

import Foundation

// MARK: - Capability Negotiation

/// Server capabilities advertised during initialize
public struct MCPServerCapabilities: Codable {
    public var tools: ToolCapability?
    public var resources: ResourceCapability?
    public var prompts: PromptCapability?
    public var logging: LoggingCapability?
    
    public init(
        tools: ToolCapability? = nil,
        resources: ResourceCapability? = nil,
        prompts: PromptCapability? = nil,
        logging: LoggingCapability? = nil
    ) {
        self.tools = tools
        self.resources = resources
        self.prompts = prompts
        self.logging = logging
    }
    
    public struct ToolCapability: Codable {
        public var listChanged: Bool?
        
        public init(listChanged: Bool? = nil) {
            self.listChanged = listChanged
        }
    }
    
    public struct ResourceCapability: Codable {
        public var subscribe: Bool?
        public var listChanged: Bool?
        
        public init(subscribe: Bool? = nil, listChanged: Bool? = nil) {
            self.subscribe = subscribe
            self.listChanged = listChanged
        }
    }
    
    public struct PromptCapability: Codable {
        public var listChanged: Bool?
        
        public init(listChanged: Bool? = nil) {
            self.listChanged = listChanged
        }
    }
    
    public struct LoggingCapability: Codable {
        public init() {}
    }
}

/// Initialize request params
public struct MCPInitializeParams: Codable {
    public let protocolVersion: String
    public let capabilities: MCPClientCapabilities
    public let clientInfo: MCPClientInfo
    
    public init(protocolVersion: String, capabilities: MCPClientCapabilities, clientInfo: MCPClientInfo) {
        self.protocolVersion = protocolVersion
        self.capabilities = capabilities
        self.clientInfo = clientInfo
    }
}

public struct MCPClientCapabilities: Codable {
    public var roots: RootsCapability?
    
    public init(roots: RootsCapability? = nil) {
        self.roots = roots
    }
    
    public struct RootsCapability: Codable {
        public var listChanged: Bool?
        
        public init(listChanged: Bool? = nil) {
            self.listChanged = listChanged
        }
    }
}

public struct MCPClientInfo: Codable {
    public let name: String
    public let version: String
    
    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }
}

/// Initialize response
public struct MCPInitializeResult: Codable {
    public let protocolVersion: String
    public let capabilities: MCPServerCapabilities
    public let serverInfo: MCPServerInfo
    
    public init(protocolVersion: String, capabilities: MCPServerCapabilities, serverInfo: MCPServerInfo) {
        self.protocolVersion = protocolVersion
        self.capabilities = capabilities
        self.serverInfo = serverInfo
    }
}

public struct MCPServerInfo: Codable {
    public let name: String
    public let version: String
    
    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }
}

// MARK: - Tool Types

/// Tool definition
public struct MCPTool: Codable {
    public let name: String
    public let description: String?
    public let inputSchema: MCPInputSchema
    
    public init(name: String, description: String? = nil, inputSchema: MCPInputSchema) {
        self.name = name
        self.description = description
        self.inputSchema = inputSchema
    }
}

/// JSON Schema for tool input
public struct MCPInputSchema: Codable {
    public let type: String  // Always "object"
    public var properties: [String: MCPPropertySchema]?
    public var required: [String]?
    
    public init(properties: [String: MCPPropertySchema]? = nil, required: [String]? = nil) {
        self.type = "object"
        self.properties = properties
        self.required = required
    }
}

/// Property schema definition
public struct MCPPropertySchema: Codable {
    public let type: String
    public let description: String?
    public let enumValues: [String]?
    
    public init(type: String, description: String? = nil, enumValues: [String]? = nil) {
        self.type = type
        self.description = description
        self.enumValues = enumValues
    }
    
    enum CodingKeys: String, CodingKey {
        case type, description
        case enumValues = "enum"
    }
}

/// List tools response
public struct MCPListToolsResult: Codable {
    public let tools: [MCPTool]
    
    public init(tools: [MCPTool]) {
        self.tools = tools
    }
}

/// Tool call request params
public struct MCPToolCallParams: Codable {
    public let name: String
    public let arguments: [String: MCPValue]?
    
    public init(name: String, arguments: [String: MCPValue]? = nil) {
        self.name = name
        self.arguments = arguments
    }
}

/// Tool call result
public struct MCPToolResult: Codable {
    public let content: [MCPContent]
    public let isError: Bool
    
    public init(content: [MCPContent], isError: Bool = false) {
        self.content = content
        self.isError = isError
    }
}

/// Content block in tool result
public enum MCPContent: Codable {
    case text(String)
    case image(data: String, mimeType: String)  // base64 encoded
    case resource(MCPResource)
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        
        switch type {
        case "text":
            let text = try container.decode(String.self, forKey: .text)
            self = .text(text)
        case "image":
            let data = try container.decode(String.self, forKey: .data)
            let mimeType = try container.decode(String.self, forKey: .mimeType)
            self = .image(data: data, mimeType: mimeType)
        case "resource":
            let resource = try container.decode(MCPResource.self, forKey: .resource)
            self = .resource(resource)
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown content type: \(type)")
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .image(let data, let mimeType):
            try container.encode("image", forKey: .type)
            try container.encode(data, forKey: .data)
            try container.encode(mimeType, forKey: .mimeType)
        case .resource(let resource):
            try container.encode("resource", forKey: .type)
            try container.encode(resource, forKey: .resource)
        }
    }
    
    private enum CodingKeys: String, CodingKey {
        case type, text, data, mimeType, resource
    }
}

// MARK: - Resource Types

/// Resource definition
public struct MCPResource: Codable {
    public let uri: String
    public let name: String
    public let title: String?
    public let description: String?
    public let mimeType: String?
    
    public init(uri: String, name: String, title: String? = nil, description: String? = nil, mimeType: String? = nil) {
        self.uri = uri
        self.name = name
        self.title = title
        self.description = description
        self.mimeType = mimeType
    }
}

/// List resources response
public struct MCPListResourcesResult: Codable {
    public let resources: [MCPResource]
    
    public init(resources: [MCPResource]) {
        self.resources = resources
    }
}

/// Read resource request params
public struct MCPReadResourceParams: Codable {
    public let uri: String
    
    public init(uri: String) {
        self.uri = uri
    }
}

/// Read resource response
public struct MCPReadResourceResult: Codable {
    public let contents: [MCPResourceContent]
    
    public init(contents: [MCPResourceContent]) {
        self.contents = contents
    }
}

/// Resource content
public struct MCPResourceContent: Codable {
    public let uri: String
    public let mimeType: String?
    public let text: String?
    public let blob: String?  // base64 encoded
    
    public init(uri: String, mimeType: String? = nil, text: String? = nil, blob: String? = nil) {
        self.uri = uri
        self.mimeType = mimeType
        self.text = text
        self.blob = blob
    }
}

// MARK: - Prompt Types

/// Prompt definition
public struct MCPPrompt: Codable {
    public let name: String
    public let description: String?
    public let arguments: [MCPPromptArgument]?
    
    public init(name: String, description: String? = nil, arguments: [MCPPromptArgument]? = nil) {
        self.name = name
        self.description = description
        self.arguments = arguments
    }
}

public struct MCPPromptArgument: Codable {
    public let name: String
    public let description: String?
    public let required: Bool?
    
    public init(name: String, description: String? = nil, required: Bool? = nil) {
        self.name = name
        self.description = description
        self.required = required
    }
}

/// List prompts response
public struct MCPListPromptsResult: Codable {
    public let prompts: [MCPPrompt]
    
    public init(prompts: [MCPPrompt]) {
        self.prompts = prompts
    }
}
