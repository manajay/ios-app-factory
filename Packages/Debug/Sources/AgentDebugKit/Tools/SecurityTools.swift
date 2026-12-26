// SecurityTools.swift
// MCP tools for permission checking and sandbox validation

import Foundation

/// Tool: Check permissions for all capabilities
public final class PermissionCheckTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "permission_check",
            description: "Check permission status for system capabilities (camera, location, contacts, etc.)",
            inputSchema: MCPInputSchema(
                properties: [
                    "capability": MCPPropertySchema(type: "string", description: "Specific capability to check (omit to check all)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        var results: [PermissionCheckResult]
        
        if let capabilityStr = arguments?["capability"]?.stringValue,
           let capability = MCPCapability(rawValue: capabilityStr) {
            results = [PermissionGuard.shared.checkPermission(capability)]
        } else {
            results = PermissionGuard.shared.checkAllPermissions()
        }
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        guard let data = try? encoder.encode(results),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode permission results")], isError: true)
        }
        
        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Preflight check before tool execution
public final class PermissionPreflightTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "permission_preflight",
            description: "Check if required permissions are available before executing a tool",
            inputSchema: MCPInputSchema(
                properties: [
                    "toolName": MCPPropertySchema(type: "string", description: "Name of the tool to check permissions for")
                ],
                required: ["toolName"]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let toolName = arguments?["toolName"]?.stringValue else {
            return MCPToolResult(content: [.text("Missing required parameter: toolName")], isError: true)
        }
        
        let requiredPermissions = PermissionGuard.shared.requiredPermissions(for: toolName)
        
        if requiredPermissions.isEmpty {
            let result: [String: MCPValue] = [
                "toolName": .string(toolName),
                "requiredPermissions": .array([]),
                "status": .string("no_permissions_required")
            ]
            return MCPToolResult(content: [.text(jsonString(result))])
        }
        
        var checkResults: [PermissionCheckResult] = []
        var allGranted = true
        
        for capability in requiredPermissions {
            let result = PermissionGuard.shared.checkPermission(capability)
            checkResults.append(result)
            if result.status == .denied || result.status == .restricted {
                allGranted = false
            }
        }
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        let response: [String: MCPValue] = [
            "toolName": .string(toolName),
            "requiredPermissions": .array(requiredPermissions.map { .string($0.rawValue) }),
            "allGranted": .bool(allGranted),
            "results": .array(checkResults.map { result in
                .dictionary([
                    "capability": .string(result.capability.rawValue),
                    "status": .string(result.status.rawValue),
                    "message": result.message != nil ? .string(result.message!) : .null
                ])
            })
        ]
        
        return MCPToolResult(content: [.text(jsonString(response))])
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Tool: Validate sandbox path safety
public final class SandboxValidateTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "sandbox_validate",
            description: "Validate if a file path is safe and within the app sandbox",
            inputSchema: MCPInputSchema(
                properties: [
                    "path": MCPPropertySchema(type: "string", description: "File path to validate")
                ],
                required: ["path"]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let path = arguments?["path"]?.stringValue else {
            return MCPToolResult(content: [.text("Missing required parameter: path")], isError: true)
        }
        
        let isSafe = SandboxGuard.shared.isSafePath(path)
        let isWithinSandbox = SandboxGuard.shared.isWithinSandbox(path)
        let sanitized = SandboxGuard.shared.sanitizePath(path)
        
        let result: [String: MCPValue] = [
            "path": .string(path),
            "isSafe": .bool(isSafe),
            "isWithinSandbox": .bool(isWithinSandbox),
            "sanitizedPath": sanitized != nil ? .string(sanitized!) : .null,
            "safePaths": .dictionary(SandboxGuard.shared.getSafePaths().mapValues { MCPValue.string($0) })
        ]
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        guard let data = try? encoder.encode(result),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode validation result")], isError: true)
        }
        
        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: List sandbox paths
public final class SandboxPathsTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "sandbox_paths",
            description: "List all accessible sandbox paths (documents, caches, temporary, bundle)",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let paths = SandboxGuard.shared.getSafePaths()
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        guard let data = try? encoder.encode(paths),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode sandbox paths")], isError: true)
        }
        
        return MCPToolResult(content: [.text(text)])
    }
}
