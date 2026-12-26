// NetworkDebugTool.swift
// MCP tools for network debugging

import Foundation
import NetworkInspector

/// Tool: Query network requests
public final class NetworkQueryTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_query",
            description: "Query network requests with filters for host, method, status code, and more",
            inputSchema: MCPInputSchema(
                properties: [
                    "host": MCPPropertySchema(type: "string", description: "Filter by host (partial match)"),
                    "method": MCPPropertySchema(type: "string", description: "Filter by HTTP method (GET, POST, etc.)"),
                    "statusCode": MCPPropertySchema(type: "integer", description: "Filter by exact status code"),
                    "failed": MCPPropertySchema(type: "boolean", description: "Filter by success/failure"),
                    "limit": MCPPropertySchema(type: "integer", description: "Maximum number of entries to return (default: 100)")
                ]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let host = arguments?["host"]?.stringValue
        let method = arguments?["method"]?.stringValue
        let statusCode = arguments?["statusCode"]?.intValue
        let failed = arguments?["failed"]?.boolValue
        let limit = arguments?["limit"]?.intValue ?? 100

        let requests = NetworkInspector.shared.getRequests(
            host: host,
            method: method,
            statusCode: statusCode,
            failed: failed,
            limit: limit
        )

        let result = NetworkQueryResult(
            total: requests.count,
            entries: requests.map { request in
                NetworkEntryDTO(
                    id: request.id.uuidString,
                    timestamp: request.timestamp,
                    method: request.method,
                    url: request.url.absoluteString,
                    host: request.url.host ?? "",
                    statusCode: request.response?.statusCode,
                    duration: request.response.map { $0.timestamp.timeIntervalSince(request.timestamp) },
                    bytesSent: request.body?.count ?? 0,
                    bytesReceived: request.response?.data?.count ?? 0,
                    error: request.error?.localizedDescription
                )
            }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(result),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode network requests")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Get network statistics
public final class NetworkStatsTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_stats",
            description: "Get network statistics including request counts, bytes transferred, and breakdowns by host/method/status",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let stats = NetworkInspector.shared.getStats()

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        guard let data = try? encoder.encode(stats),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode network stats")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Get network request details
public final class NetworkDetailTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_detail",
            description: "Get detailed information about a specific network request including headers and body",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "string", description: "Request ID (UUID)")
                ],
                required: ["id"]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let idString = arguments?["id"]?.stringValue,
              let id = UUID(uuidString: idString) else {
            return MCPToolResult(content: [.text("Invalid or missing request ID")], isError: true)
        }

        guard let request = NetworkInspector.shared.getRequest(id: id) else {
            return MCPToolResult(content: [.text("Request not found: \(idString)")], isError: true)
        }

        let detail = NetworkDetailDTO(
            id: request.id.uuidString,
            timestamp: request.timestamp,
            method: request.method,
            url: request.url.absoluteString,
            requestHeaders: request.headers,
            requestBody: request.body.flatMap { String(data: $0, encoding: .utf8) },
            statusCode: request.response?.statusCode,
            responseHeaders: request.response?.headers,
            responseBody: request.response?.data.flatMap { String(data: $0, encoding: .utf8) },
            duration: request.response.map { $0.timestamp.timeIntervalSince(request.timestamp) },
            error: request.error?.localizedDescription
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(detail),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode network detail")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Clear network requests
public final class NetworkClearTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_clear",
            description: "Clear all recorded network requests",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        NetworkInspector.shared.clearRequests()
        return MCPToolResult(content: [.text("Network requests cleared")])
    }
}

/// Tool: Enable/disable network inspection
public final class NetworkToggleTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_toggle",
            description: "Enable or disable network request inspection",
            inputSchema: MCPInputSchema(
                properties: [
                    "enabled": MCPPropertySchema(type: "boolean", description: "True to enable, false to disable")
                ],
                required: ["enabled"]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let enabled = arguments?["enabled"]?.boolValue else {
            return MCPToolResult(content: [.text("Missing 'enabled' parameter")], isError: true)
        }

        if enabled {
            NetworkInspector.shared.enable()
        } else {
            NetworkInspector.shared.disable()
        }

        let status = enabled ? "enabled" : "disabled"
        return MCPToolResult(content: [.text("Network inspection \(status)")])
    }
}

// MARK: - DTOs

private struct NetworkQueryResult: Codable {
    let total: Int
    let entries: [NetworkEntryDTO]
}

private struct NetworkEntryDTO: Codable {
    let id: String
    let timestamp: Date
    let method: String
    let url: String
    let host: String
    let statusCode: Int?
    let duration: TimeInterval?
    let bytesSent: Int
    let bytesReceived: Int
    let error: String?
}

private struct NetworkDetailDTO: Codable {
    let id: String
    let timestamp: Date
    let method: String
    let url: String
    let requestHeaders: [String: String]
    let requestBody: String?
    let statusCode: Int?
    let responseHeaders: [String: String]?
    let responseBody: String?
    let duration: TimeInterval?
    let error: String?
}
