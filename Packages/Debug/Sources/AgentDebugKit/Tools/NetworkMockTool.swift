// NetworkMockTool.swift
// MCP tools for network request mocking

import Foundation

/// Tool: Add a mock rule
public final class NetworkMockAddTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_add",
            description: "Add a mock rule for network requests",
            inputSchema: MCPInputSchema(
                properties: [
                    "url": MCPPropertySchema(type: "string", description: "URL pattern to match (supports wildcards: *)"),
                    "method": MCPPropertySchema(type: "string", description: "HTTP method (GET, POST, etc.) - optional"),
                    "statusCode": MCPPropertySchema(type: "integer", description: "Response status code (default: 200)"),
                    "responseBody": MCPPropertySchema(type: "string", description: "Response body (JSON string or plain text)"),
                    "responseHeaders": MCPPropertySchema(type: "object", description: "Response headers"),
                    "delay": MCPPropertySchema(type: "number", description: "Response delay in seconds (default: 0)"),
                    "enabled": MCPPropertySchema(type: "boolean", description: "Whether the rule is enabled (default: true)")
                ],
                required: ["url"]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let urlPattern = arguments?["url"]?.stringValue else {
            return MCPToolResult(content: [.text("Missing required parameter: url")], isError: true)
        }

        let method = arguments?["method"]?.stringValue?.uppercased()
        let statusCode = arguments?["statusCode"]?.intValue ?? 200
        let responseBody = arguments?["responseBody"]?.stringValue ?? ""
        let delay = arguments?["delay"]?.doubleValue ?? 0
        let enabled = arguments?["enabled"]?.boolValue ?? true

        var responseHeaders: [String: String] = [:]
        if let headers = arguments?["responseHeaders"]?.dictionaryValue {
            for (key, value) in headers {
                responseHeaders[key] = value.stringValue ?? ""
            }
        }

        let rule = NetworkMockRule(
            id: UUID(),
            urlPattern: urlPattern,
            method: method,
            statusCode: statusCode,
            responseBody: responseBody,
            responseHeaders: responseHeaders,
            delay: delay,
            enabled: enabled,
            createdAt: Date()
        )

        NetworkMockManager.shared.addRule(rule)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(rule),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Mock rule added but failed to encode")], isError: true)
        }

        return MCPToolResult(content: [.text("Mock rule added:\n\(text)")])
    }
}

/// Tool: List mock rules
public final class NetworkMockListTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_list",
            description: "List all mock rules",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let rules = NetworkMockManager.shared.getRules()

        let result = MockRuleListResult(
            total: rules.count,
            enabled: rules.filter { $0.enabled }.count,
            rules: rules
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(result),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode mock rules")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }
}

/// Tool: Remove a mock rule
public final class NetworkMockRemoveTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_remove",
            description: "Remove a mock rule by ID",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "string", description: "Rule ID (UUID)")
                ],
                required: ["id"]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let idString = arguments?["id"]?.stringValue,
              let id = UUID(uuidString: idString) else {
            return MCPToolResult(content: [.text("Invalid or missing rule ID")], isError: true)
        }

        if NetworkMockManager.shared.removeRule(id: id) {
            return MCPToolResult(content: [.text("Mock rule removed: \(idString)")])
        } else {
            return MCPToolResult(content: [.text("Mock rule not found: \(idString)")], isError: true)
        }
    }
}

/// Tool: Enable/disable mock rules
public final class NetworkMockToggleTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_toggle",
            description: "Enable or disable a mock rule, or all rules",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "string", description: "Rule ID (UUID) - omit to toggle all"),
                    "enabled": MCPPropertySchema(type: "boolean", description: "True to enable, false to disable")
                ],
                required: ["enabled"]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        guard let enabled = arguments?["enabled"]?.boolValue else {
            return MCPToolResult(content: [.text("Missing required parameter: enabled")], isError: true)
        }

        if let idString = arguments?["id"]?.stringValue,
           let id = UUID(uuidString: idString) {
            if NetworkMockManager.shared.setRuleEnabled(id: id, enabled: enabled) {
                let status = enabled ? "enabled" : "disabled"
                return MCPToolResult(content: [.text("Mock rule \(status): \(idString)")])
            } else {
                return MCPToolResult(content: [.text("Mock rule not found: \(idString)")], isError: true)
            }
        } else {
            NetworkMockManager.shared.setAllRulesEnabled(enabled)
            let status = enabled ? "enabled" : "disabled"
            return MCPToolResult(content: [.text("All mock rules \(status)")])
        }
    }
}

/// Tool: Clear all mock rules
public final class NetworkMockClearTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_clear",
            description: "Clear all mock rules",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        NetworkMockManager.shared.clearRules()
        return MCPToolResult(content: [.text("All mock rules cleared")])
    }
}

/// Tool: Enable/disable mock interception
public final class NetworkMockEnableTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "network_mock_enable",
            description: "Enable or disable mock interception globally",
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
            return MCPToolResult(content: [.text("Missing required parameter: enabled")], isError: true)
        }

        if enabled {
            NetworkMockManager.shared.enable()
        } else {
            NetworkMockManager.shared.disable()
        }

        let status = enabled ? "enabled" : "disabled"
        return MCPToolResult(content: [.text("Mock interception \(status)")])
    }
}

// MARK: - Mock Rule Model

public struct NetworkMockRule: Codable, Identifiable {
    public let id: UUID
    public let urlPattern: String
    public let method: String?
    public let statusCode: Int
    public let responseBody: String
    public let responseHeaders: [String: String]
    public let delay: Double
    public var enabled: Bool
    public let createdAt: Date

    public init(
        id: UUID,
        urlPattern: String,
        method: String?,
        statusCode: Int,
        responseBody: String,
        responseHeaders: [String: String],
        delay: Double,
        enabled: Bool,
        createdAt: Date
    ) {
        self.id = id
        self.urlPattern = urlPattern
        self.method = method
        self.statusCode = statusCode
        self.responseBody = responseBody
        self.responseHeaders = responseHeaders
        self.delay = delay
        self.enabled = enabled
        self.createdAt = createdAt
    }

    /// Check if this rule matches a request
    public func matches(url: URL, method: String) -> Bool {
        // Check method
        if let ruleMethod = self.method, ruleMethod != method.uppercased() {
            return false
        }

        // Check URL pattern
        let urlString = url.absoluteString
        let pattern = urlPattern.replacingOccurrences(of: "*", with: ".*")

        if let regex = try? NSRegularExpression(pattern: "^\(pattern)$", options: .caseInsensitive) {
            let range = NSRange(urlString.startIndex..., in: urlString)
            return regex.firstMatch(in: urlString, options: [], range: range) != nil
        }

        // Fallback to simple contains check
        return urlString.contains(urlPattern)
    }
}

// MARK: - Mock Manager

public final class NetworkMockManager {

    public static let shared = NetworkMockManager()

    private var rules: [NetworkMockRule] = []
    private let lock = NSLock()
    public private(set) var isEnabled: Bool = false

    private init() {}

    public func addRule(_ rule: NetworkMockRule) {
        lock.lock()
        defer { lock.unlock() }
        rules.append(rule)
    }

    public func getRules() -> [NetworkMockRule] {
        lock.lock()
        defer { lock.unlock() }
        return rules
    }

    public func removeRule(id: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let index = rules.firstIndex(where: { $0.id == id }) else {
            return false
        }
        rules.remove(at: index)
        return true
    }

    public func setRuleEnabled(id: UUID, enabled: Bool) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let index = rules.firstIndex(where: { $0.id == id }) else {
            return false
        }
        rules[index].enabled = enabled
        return true
    }

    public func setAllRulesEnabled(_ enabled: Bool) {
        lock.lock()
        defer { lock.unlock() }
        for i in rules.indices {
            rules[i].enabled = enabled
        }
    }

    public func clearRules() {
        lock.lock()
        defer { lock.unlock() }
        rules.removeAll()
    }

    public func enable() {
        isEnabled = true
    }

    public func disable() {
        isEnabled = false
    }

    /// Find a matching mock rule for a request
    public func findMatchingRule(url: URL, method: String) -> NetworkMockRule? {
        guard isEnabled else { return nil }

        lock.lock()
        defer { lock.unlock() }

        return rules.first { $0.enabled && $0.matches(url: url, method: method) }
    }
}

// MARK: - Result Models

private struct MockRuleListResult: Codable {
    let total: Int
    let enabled: Int
    let rules: [NetworkMockRule]
}
