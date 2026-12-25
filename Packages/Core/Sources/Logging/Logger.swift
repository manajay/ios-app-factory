import Foundation

/// Severity levels supported by ``Logger``. Raw values are ordered from least
/// to most severe and can be used when filtering or persisting events.
public enum LogLevel: Int, Comparable, Sendable {
    case debug = 0
    case info = 1
    case warning = 2
    case error = 3

    public var label: String {
        switch self {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .warning: return "WARNING"
        case .error: return "ERROR"
        }
    }

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A small, mockable logging interface. The convenience methods apply the
/// configured minimum level before calling ``write``.
public protocol Logger {
    var minimumLevel: LogLevel { get }

    func write(
        level: LogLevel,
        message: String,
        module: String?,
        file: StaticString,
        function: StaticString,
        line: UInt
    )
}

public extension Logger {
    func log(
        _ level: LogLevel,
        _ message: @autoclosure () -> String,
        module: String? = nil,
        file: StaticString = #file,
        function: StaticString = #function,
        line: UInt = #line
    ) {
        guard level >= minimumLevel else { return }
        write(
            level: level,
            message: message(),
            module: module,
            file: file,
            function: function,
            line: line
        )
    }

    func debug(
        _ message: @autoclosure () -> String,
        module: String? = nil,
        file: StaticString = #file,
        function: StaticString = #function,
        line: UInt = #line
    ) {
        log(.debug, message(), module: module, file: file, function: function, line: line)
    }

    func info(
        _ message: @autoclosure () -> String,
        module: String? = nil,
        file: StaticString = #file,
        function: StaticString = #function,
        line: UInt = #line
    ) {
        log(.info, message(), module: module, file: file, function: function, line: line)
    }

    func warning(
        _ message: @autoclosure () -> String,
        module: String? = nil,
        file: StaticString = #file,
        function: StaticString = #function,
        line: UInt = #line
    ) {
        log(.warning, message(), module: module, file: file, function: function, line: line)
    }

    func error(
        _ message: @autoclosure () -> String,
        module: String? = nil,
        file: StaticString = #file,
        function: StaticString = #function,
        line: UInt = #line
    ) {
        log(.error, message(), module: module, file: file, function: function, line: line)
    }
}
