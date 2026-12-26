// LogSystem.swift
// Runtime log capture and query system for AgentDebugKit

import Foundation

/// Log level
public enum LogLevel: Int, Codable, Comparable {
    case debug = 0
    case info = 1
    case warning = 2
    case error = 3
    case critical = 4
    
    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
    
    public var name: String {
        switch self {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .warning: return "WARN"
        case .error: return "ERROR"
        case .critical: return "CRITICAL"
        }
    }
}

/// Log entry
public struct LogEntry: Codable {
    public let id: UUID
    public let timestamp: Date
    public let level: LogLevel
    public let category: String
    public let message: String
    public let file: String
    public let line: Int
    public let function: String
    
    public init(
        level: LogLevel,
        category: String,
        message: String,
        file: String = #file,
        line: Int = #line,
        function: String = #function
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.level = level
        self.category = category
        self.message = message
        self.file = (file as NSString).lastPathComponent
        self.line = line
        self.function = function
    }
}

/// Log system - captures and stores runtime logs
public final class LogSystem {
    
    public static let shared = LogSystem()
    
    /// Maximum entries to keep in memory
    private let maxEntries: Int
    
    /// Current log entries
    private var entries: [LogEntry] = []
    
    /// Lock for thread safety
    private let lock = NSLock()
    
    /// Minimum log level to capture
    public var minLevel: LogLevel = .debug
    
    /// Log output handler (e.g., for forwarding to console)
    public var outputHandler: ((LogEntry) -> Void)?
    
    private init(maxEntries: Int = 10000) {
        self.maxEntries = maxEntries
    }
    
    /// Log a message
    public func log(
        _ level: LogLevel,
        category: String,
        message: String,
        file: String = #file,
        line: Int = #line,
        function: String = #function
    ) {
        guard level >= minLevel else { return }
        
        let entry = LogEntry(
            level: level,
            category: category,
            message: message,
            file: file,
            line: line,
            function: function
        )
        
        lock.lock()
        entries.append(entry)
        
        // Trim old entries if over limit
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        lock.unlock()
        
        // Forward to output handler
        outputHandler?(entry)
        
        // Also print to console in debug
        #if DEBUG
        let formatted = "[\(entry.level.name)] [\(entry.category)] \(entry.message) (\(entry.file):\(entry.line))"
        print(formatted)
        #endif
    }
    
    /// Get all log entries
    public func getEntries() -> [LogEntry] {
        lock.lock()
        defer { lock.unlock() }
        return entries
    }
    
    /// Get entries filtered by criteria
    public func getEntries(
        level: LogLevel? = nil,
        category: String? = nil,
        since: Date? = nil,
        limit: Int? = nil
    ) -> [LogEntry] {
        lock.lock()
        defer { lock.unlock() }
        
        var result = entries
        
        if let level = level {
            result = result.filter { $0.level >= level }
        }
        
        if let category = category {
            result = result.filter { $0.category == category }
        }
        
        if let since = since {
            result = result.filter { $0.timestamp >= since }
        }
        
        if let limit = limit, result.count > limit {
            result = Array(result.suffix(limit))
        }
        
        return result
    }
    
    /// Get log statistics
    public func getStats() -> LogStats {
        lock.lock()
        defer { lock.unlock() }
        
        var byLevel: [String: Int] = [:]
        var byCategory: [String: Int] = [:]
        
        for entry in entries {
            byLevel[entry.level.name, default: 0] += 1
            byCategory[entry.category, default: 0] += 1
        }
        
        return LogStats(
            totalEntries: entries.count,
            byLevel: byLevel,
            byCategory: byCategory,
            oldestEntry: entries.first?.timestamp,
            newestEntry: entries.last?.timestamp
        )
    }
    
    /// Clear all log entries
    public func clear() {
        lock.lock()
        entries.removeAll()
        lock.unlock()
    }
    
    /// Export logs as JSON string
    public func exportJSON(entries: [LogEntry]? = nil) -> String {
        let logs = entries ?? getEntries()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        
        guard let data = try? encoder.encode(logs) else {
            return "[]"
        }
        
        return String(data: data, encoding: .utf8) ?? "[]"
    }
}

/// Log statistics
public struct LogStats: Codable {
    public let totalEntries: Int
    public let byLevel: [String: Int]
    public let byCategory: [String: Int]
    public let oldestEntry: Date?
    public let newestEntry: Date?
}

// MARK: - Convenience Logging Functions

/// Global log function
public func agentLog(
    _ level: LogLevel,
    category: String,
    _ message: String,
    file: String = #file,
    line: Int = #line,
    function: String = #function
) {
    LogSystem.shared.log(level, category: category, message: message, file: file, line: line, function: function)
}

/// Debug log
public func logDebug(_ category: String, _ message: String, file: String = #file, line: Int = #line) {
    agentLog(.debug, category: category, message, file: file, line: line)
}

/// Info log
public func logInfo(_ category: String, _ message: String, file: String = #file, line: Int = #line) {
    agentLog(.info, category: category, message, file: file, line: line)
}

/// Warning log
public func logWarning(_ category: String, _ message: String, file: String = #file, line: Int = #line) {
    agentLog(.warning, category: category, message, file: file, line: line)
}

/// Error log
public func logError(_ category: String, _ message: String, file: String = #file, line: Int = #line) {
    agentLog(.error, category: category, message, file: file, line: line)
}

/// Critical log
public func logCritical(_ category: String, _ message: String, file: String = #file, line: Int = #line) {
    agentLog(.critical, category: category, message, file: file, line: line)
}
