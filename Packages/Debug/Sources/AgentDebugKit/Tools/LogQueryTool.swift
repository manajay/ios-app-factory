// LogQueryTool.swift
// MCP tool for querying runtime logs

import Foundation

/// Tool: Query runtime logs
public final class LogQueryTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_query",
            description: "Query runtime logs with filters for level, category, and time range",
            inputSchema: MCPInputSchema(
                properties: [
                    "level": MCPPropertySchema(type: "string", description: "Minimum log level: debug, info, warning, error, critical", enumValues: ["debug", "info", "warning", "error", "critical"]),
                    "category": MCPPropertySchema(type: "string", description: "Filter by log category"),
                    "limit": MCPPropertySchema(type: "integer", description: "Maximum number of entries to return (default: 100)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let level = parseLevel(arguments?["level"]?.stringValue)
        let category = arguments?["category"]?.stringValue
        let limit = arguments?["limit"]?.intValue ?? 100
        
        let entries = LogSystem.shared.getEntries(
            level: level,
            category: category,
            limit: limit
        )
        
        let result = LogQueryResult(
            total: entries.count,
            entries: entries.map { entry in
                LogEntryDTO(
                    timestamp: entry.timestamp,
                    level: entry.level.name,
                    category: entry.category,
                    message: entry.message,
                    location: "\(entry.file):\(entry.line)"
                )
            }
        )
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        
        guard let data = try? encoder.encode(result),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode log entries")], isError: true)
        }
        
        return MCPToolResult(content: [.text(text)])
    }
    
    private func parseLevel(_ value: String?) -> LogLevel? {
        guard let value = value?.lowercased() else { return nil }
        switch value {
        case "debug": return .debug
        case "info": return .info
        case "warning", "warn": return .warning
        case "error": return .error
        case "critical": return .critical
        default: return nil
        }
    }
}

/// Tool: Get log statistics
public final class LogStatsTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_stats",
            description: "Get log statistics including entry counts by level and category",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let stats = LogSystem.shared.getStats()
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        
        guard let data = try? encoder.encode(stats),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode log stats")], isError: true)
        }
        
        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Clear logs
public final class LogClearTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_clear",
            description: "Clear all runtime log entries",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        LogSystem.shared.clear()
        return MCPToolResult(content: [.text("Log entries cleared")])
    }
}

// MARK: - DTOs

private struct LogQueryResult: Codable {
    let total: Int
    let entries: [LogEntryDTO]
}

private struct LogEntryDTO: Codable {
    let timestamp: Date
    let level: String
    let category: String
    let message: String
    let location: String
}
