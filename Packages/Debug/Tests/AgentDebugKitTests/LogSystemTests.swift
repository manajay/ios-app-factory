// LogSystemTests.swift
// Tests for the runtime log system

import XCTest
@testable import AgentDebugKit

final class LogSystemTests: XCTestCase {
    
    var logSystem: LogSystem!
    
    override func setUp() {
        super.setUp()
        logSystem = LogSystem.shared
        logSystem.clear()
    }
    
    override func tearDown() {
        logSystem.clear()
        super.tearDown()
    }
    
    // MARK: - Basic Logging Tests
    
    func testLogDebug() {
        logDebug("Test", "Debug message")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.level, .debug)
        XCTAssertEqual(entries.first?.category, "Test")
        XCTAssertEqual(entries.first?.message, "Debug message")
    }
    
    func testLogInfo() {
        logInfo("Test", "Info message")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.level, .info)
    }
    
    func testLogWarning() {
        logWarning("Test", "Warning message")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.level, .warning)
    }
    
    func testLogError() {
        logError("Test", "Error message")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.level, .error)
    }
    
    func testLogCritical() {
        logCritical("Test", "Critical message")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.level, .critical)
    }
    
    // MARK: - Filter Tests
    
    func testFilterByLevel() {
        logDebug("Test", "Debug")
        logInfo("Test", "Info")
        logWarning("Test", "Warning")
        logError("Test", "Error")
        
        let warnings = logSystem.getEntries(level: .warning)
        XCTAssertEqual(warnings.count, 2) // warning + error
        
        let errors = logSystem.getEntries(level: .error)
        XCTAssertEqual(errors.count, 1)
    }
    
    func testFilterByCategory() {
        logInfo("Network", "Request sent")
        logInfo("UI", "View loaded")
        logInfo("Network", "Response received")
        
        let networkLogs = logSystem.getEntries(category: "Network")
        XCTAssertEqual(networkLogs.count, 2)
        
        let uiLogs = logSystem.getEntries(category: "UI")
        XCTAssertEqual(uiLogs.count, 1)
    }
    
    func testFilterByLimit() {
        for i in 0..<100 {
            logInfo("Test", "Message \(i)")
        }
        
        let limited = logSystem.getEntries(limit: 10)
        XCTAssertEqual(limited.count, 10)
        
        // Should get the latest 10
        XCTAssertEqual(limited.first?.message, "Message 90")
        XCTAssertEqual(limited.last?.message, "Message 99")
    }
    
    // MARK: - Statistics Tests
    
    func testLogStats() {
        logDebug("Network", "Debug 1")
        logInfo("Network", "Info 1")
        logInfo("UI", "Info 2")
        logWarning("Network", "Warning 1")
        logError("DB", "Error 1")
        
        let stats = logSystem.getStats()
        
        XCTAssertEqual(stats.totalEntries, 5)
        XCTAssertEqual(stats.byLevel["DEBUG"], 1)
        XCTAssertEqual(stats.byLevel["INFO"], 2)
        XCTAssertEqual(stats.byLevel["WARN"], 1)
        XCTAssertEqual(stats.byLevel["ERROR"], 1)
        
        XCTAssertEqual(stats.byCategory["Network"], 3)
        XCTAssertEqual(stats.byCategory["UI"], 1)
        XCTAssertEqual(stats.byCategory["DB"], 1)
    }
    
    // MARK: - Clear Tests
    
    func testClearLogs() {
        logInfo("Test", "Message 1")
        logInfo("Test", "Message 2")
        
        XCTAssertEqual(logSystem.getEntries().count, 2)
        
        logSystem.clear()
        
        XCTAssertEqual(logSystem.getEntries().count, 0)
    }
    
    // MARK: - Export Tests
    
    func testExportJSON() {
        logInfo("Test", "Test message")
        
        let json = logSystem.exportJSON()
        
        XCTAssertTrue(json.contains("Test message"))
        XCTAssertTrue(json.contains("INFO"))
        XCTAssertTrue(json.contains("Test"))
    }
    
    // MARK: - Min Level Tests
    
    func testMinLevel() {
        logSystem.minLevel = .warning
        
        logDebug("Test", "Debug")
        logInfo("Test", "Info")
        logWarning("Test", "Warning")
        logError("Test", "Error")
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 2) // Only warning and error
        
        // Reset
        logSystem.minLevel = .debug
    }
    
    // MARK: - Log Entry Properties Tests
    
    func testLogEntryProperties() {
        logInfo("TestCategory", "Test message")
        
        let entry = logSystem.getEntries().first!
        
        XCTAssertNotNil(entry.id)
        XCTAssertNotNil(entry.timestamp)
        XCTAssertEqual(entry.category, "TestCategory")
        XCTAssertEqual(entry.message, "Test message")
        XCTAssertFalse(entry.file.isEmpty)
        XCTAssertGreaterThan(entry.line, 0)
        XCTAssertFalse(entry.function.isEmpty)
    }
    
    // MARK: - Thread Safety Tests
    
    func testConcurrentLogging() {
        let expectation = XCTestExpectation(description: "Concurrent logging")
        let queue = DispatchQueue(label: "test.concurrent", attributes: .concurrent)
        
        for i in 0..<100 {
            queue.async {
                logInfo("Concurrent", "Message \(i)")
            }
        }
        
        queue.async(flags: .barrier) {
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 5.0)
        
        let entries = logSystem.getEntries()
        XCTAssertEqual(entries.count, 100)
    }
}
