import Foundation
import XCTest
@testable import AppFactoryLogging

final class FileLoggerTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppFactoryCore-Logs-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    func testWritesMessagesWithDefaultAndCallSiteModulesAndAppliesRotation() throws {
        let rotation = LogRotationConfiguration(
            maximumFileSize: 2_048,
            maximumNumberOfFiles: 4,
            rollingFrequency: 300
        )
        let configuration = LoggingConfiguration(
            directory: directory,
            defaultModule: "App",
            minimumLevel: .debug,
            rotation: rotation,
            consoleOutput: false
        )
        let logger = CocoaLumberjackLogger(configuration: configuration)

        logger.info("file-message", module: "Networking")
        logger.error("failure-message")
        logger.flush()

        let files = logger.allLogFiles()
        XCTAssertFalse(files.isEmpty)
        let contents = try files.map { try String(contentsOf: $0, encoding: .utf8) }.joined()
        XCTAssertTrue(contents.contains("file-message"), "Missing message in \(contents)")
        XCTAssertTrue(contents.contains("[Networking]"), "Missing call-site module in \(contents)")
        XCTAssertTrue(contents.contains("failure-message"))
        XCTAssertTrue(contents.contains("[App]"), "Missing default module in \(contents)")
        XCTAssertTrue(contents.contains("[ERROR]"))

        XCTAssertEqual(logger.fileLogger.maximumFileSize, 2_048)
        XCTAssertEqual(logger.fileLogger.logFileManager.maximumNumberOfLogFiles, 4)
        XCTAssertEqual(logger.fileLogger.rollingFrequency, 300, accuracy: 0.001)
    }
}
