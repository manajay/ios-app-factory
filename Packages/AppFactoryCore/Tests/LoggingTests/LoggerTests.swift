import Foundation
import XCTest
@testable import AppFactoryLogging

final class LoggerTests: XCTestCase {
    func testConvenienceMethodsForwardLevelMessageAndModule() {
        let logger = RecordingLogger(minimumLevel: .debug)

        logger.debug("debug-message", module: "Networking")
        logger.info("info-message")
        logger.warning("warning-message", module: "Persistence")
        logger.error("error-message")

        XCTAssertEqual(logger.events.map(\.level), [.debug, .info, .warning, .error])
        XCTAssertEqual(logger.events.map(\.message), [
            "debug-message", "info-message", "warning-message", "error-message"
        ])
        XCTAssertEqual(logger.events[0].module, "Networking")
        XCTAssertNil(logger.events[1].module)
        XCTAssertEqual(logger.events[2].module, "Persistence")
    }

    func testMinimumLevelFiltersLowerPriorityMessages() {
        let logger = RecordingLogger(minimumLevel: .warning)

        logger.debug("hidden-debug")
        logger.info("hidden-info")
        logger.warning("visible-warning")
        logger.error("visible-error")

        XCTAssertEqual(logger.events.map(\.message), ["visible-warning", "visible-error"])
    }
}

private struct LogRecord {
    let level: LogLevel
    let message: String
    let module: String?
}

private final class RecordingLogger: Logger {
    let minimumLevel: LogLevel
    private(set) var events: [LogRecord] = []

    init(minimumLevel: LogLevel) {
        self.minimumLevel = minimumLevel
    }

    func write(
        level: LogLevel,
        message: String,
        module: String?,
        file: StaticString,
        function: StaticString,
        line: UInt
    ) {
        events.append(LogRecord(level: level, message: message, module: module))
    }
}
