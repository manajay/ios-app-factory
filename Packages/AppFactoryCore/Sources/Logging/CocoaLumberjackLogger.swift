import CocoaLumberjackSwift
import Foundation

/// CocoaLumberjack-backed logger with file rotation, optional console output,
/// and per-call module tags. Each instance owns its `DDLog` pipeline, so tests
/// and independent app modules do not mutate one global logger registry.
public final class CocoaLumberjackLogger: Logger {
    public let minimumLevel: LogLevel
    public let configuration: LoggingConfiguration

    let fileLogger: DDFileLogger
    private let log = DDLog()
    private let defaultModule: String?

    public init(configuration: LoggingConfiguration = LoggingConfiguration()) {
        self.configuration = configuration
        self.minimumLevel = configuration.minimumLevel
        self.defaultModule = configuration.defaultModule

        try? FileManager.default.createDirectory(
            at: configuration.directory,
            withIntermediateDirectories: true
        )

        let fileManager = DDLogFileManagerDefault(logsDirectory: configuration.directory.path)
        fileManager.maximumNumberOfLogFiles = configuration.rotation.maximumNumberOfFiles

        fileLogger = DDFileLogger(logFileManager: fileManager)
        fileLogger.maximumFileSize = configuration.rotation.maximumFileSize
        fileLogger.rollingFrequency = configuration.rotation.rollingFrequency
        fileLogger.logFormatter = ModuleLogFormatter(defaultModule: configuration.defaultModule)
        log.add(fileLogger)

        if configuration.consoleOutput {
            log.add(DDOSLogger.sharedInstance)
        }
    }

    public func write(
        level: LogLevel,
        message: String,
        module: String?,
        file: StaticString,
        function: StaticString,
        line: UInt
    ) {
        let flag = level.ddFlag
        let logMessage = DDLogMessage(
            format: message,
            formatted: message,
            level: level.ddLevel,
            flag: flag,
            context: 0,
            file: String(describing: file),
            function: String(describing: function),
            line: line,
            tag: module,
            options: DDLogMessageOptions(),
            timestamp: nil
        )
        log.log(asynchronous: true, message: logMessage)
    }

    /// Blocks until pending messages have been written to all outputs.
    public func flush() {
        log.flushLog()
    }

    /// Returns log file URLs, including the currently active file.
    public func allLogFiles() -> [URL] {
        flush()
        return fileLogger.logFileManager.sortedLogFilePaths.map { URL(fileURLWithPath: $0) }
    }

    /// Removes all files currently known to the log file manager.
    public func clearLogs() {
        flush()
        for url in allLogFiles() {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

private extension LogLevel {
    var ddFlag: DDLogFlag {
        switch self {
        case .debug: return .debug
        case .info: return .info
        case .warning: return .warning
        case .error: return .error
        }
    }

    var ddLevel: DDLogLevel {
        switch self {
        case .debug: return .debug
        case .info: return .info
        case .warning: return .warning
        case .error: return .error
        }
    }
}

/// Formats messages as `timestamp [LEVEL] [module] message`.
private final class ModuleLogFormatter: NSObject, DDLogFormatter {
    private let defaultModule: String?
    private let timestampFormatter = ISO8601DateFormatter()

    init(defaultModule: String?) {
        self.defaultModule = defaultModule
        super.init()
    }

    func format(message logMessage: DDLogMessage) -> String? {
        let level: LogLevel
        switch logMessage.flag {
        case .error: level = .error
        case .warning: level = .warning
        case .info: level = .info
        default: level = .debug
        }

        let module = (logMessage.representedObject as? String) ?? defaultModule
        let timestamp = timestampFormatter.string(from: logMessage.timestamp)
        if let module {
            return "\(timestamp) [\(level.label)] [\(module)] \(logMessage.message)"
        }
        return "\(timestamp) [\(level.label)] \(logMessage.message)"
    }
}
