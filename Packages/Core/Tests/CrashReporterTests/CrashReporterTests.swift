import XCTest
@testable import CrashReporter

final class CrashReporterTests: XCTestCase {

    // MARK: - InMemoryCrashReporter

    func testRecordErrorAfterStart() async throws {
        let reporter = InMemoryCrashReporter()
        await reporter.start()

        await reporter.recordError(TestError.sample)

        let reports = await reporter.pendingReports()
        XCTAssertEqual(reports.count, 1)
        XCTAssertEqual(reports.first?.type, .error)
        XCTAssertTrue(reports.first?.message.contains("sample") == true)
    }

    func testRecordErrorBeforeStartIsIgnored() async throws {
        let reporter = InMemoryCrashReporter()
        // Not started
        await reporter.recordError(TestError.sample)
        let reports = await reporter.pendingReports()
        XCTAssertEqual(reports.count, 0)
    }

    func testBreadcrumbsAreIncludedInErrorReport() async throws {
        let reporter = InMemoryCrashReporter()
        await reporter.start()

        await reporter.recordBreadcrumb(message: "step 1", category: "nav")
        await reporter.recordBreadcrumb(message: "step 2", category: "action")
        await reporter.recordError(TestError.sample)

        let reports = await reporter.pendingReports()
        let breadcrumbs = reports.first?.breadcrumbs ?? []
        XCTAssertEqual(breadcrumbs.count, 2)
        XCTAssertEqual(breadcrumbs[0].message, "step 1")
        XCTAssertEqual(breadcrumbs[1].message, "step 2")
    }

    func testBreadcrumbsRespectMaxCount() async throws {
        let config = CrashReporterConfig(maxBreadcrumbs: 3)
        let reporter = InMemoryCrashReporter(config: config)
        await reporter.start()

        for i in 0..<5 {
            await reporter.recordBreadcrumb(message: "msg-\(i)")
        }

        await reporter.recordError(TestError.sample)
        let reports = await reporter.pendingReports()
        let breadcrumbs = reports.first?.breadcrumbs ?? []
        XCTAssertEqual(breadcrumbs.count, 3)
        XCTAssertEqual(breadcrumbs.map(\.message), ["msg-2", "msg-3", "msg-4"])
    }

    func testClearReportsRemovesOnlySpecifiedIds() async throws {
        let reporter = InMemoryCrashReporter()
        await reporter.start()

        await reporter.recordError(TestError.a)
        await reporter.recordError(TestError.b)
        await reporter.recordError(TestError.c)

        let all = await reporter.pendingReports()
        XCTAssertEqual(all.count, 3)

        let idToRemove = all[1].id
        await reporter.clearReports(ids: [idToRemove])

        let remaining = await reporter.pendingReports()
        XCTAssertEqual(remaining.count, 2)
        XCTAssertFalse(remaining.contains { $0.id == idToRemove })
    }

    func testResetClearsAllState() async throws {
        let reporter = InMemoryCrashReporter()
        await reporter.start()
        await reporter.recordError(TestError.sample)
        await reporter.recordBreadcrumb(message: "test")

        await reporter.reset()

        let reports = await reporter.pendingReports()
        let started = await reporter.isStarted
        XCTAssertEqual(reports.count, 0)
        XCTAssertFalse(started)
    }

    // MARK: - Config

    func testConfigDefaults() {
        let config = CrashReporterConfig()
        XCTAssertTrue(config.enabled)
        XCTAssertEqual(config.maxBreadcrumbs, 50)
        XCTAssertEqual(config.sampleRate, 1.0)
        XCTAssertNil(config.storageDirectory)
    }

    func testConfigClampsValues() {
        let config = CrashReporterConfig(maxBreadcrumbs: -5, sampleRate: 2.0)
        XCTAssertEqual(config.maxBreadcrumbs, 1) // clamped to min 1
        XCTAssertEqual(config.sampleRate, 1.0)   // clamped to max 1.0
    }

    // MARK: - Storage

    func testStorageWriteAndRead() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("crash-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = CrashReportStorage(directory: tempDir)
        let report = CrashReport(
            type: .error,
            message: "test error",
            breadcrumbs: [CrashBreadcrumb(message: "crumb")],
            extra: ["key": "value"]
        )
        storage.write(report)

        let loaded = storage.readAll()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.id, report.id)
        XCTAssertEqual(loaded.first?.message, "test error")
        XCTAssertEqual(loaded.first?.breadcrumbs.first?.message, "crumb")
        XCTAssertEqual(loaded.first?.extra["key"], "value")
    }

    func testStorageRemove() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("crash-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = CrashReportStorage(directory: tempDir)
        let report1 = CrashReport(type: .error, message: "a")
        let report2 = CrashReport(type: .error, message: "b")
        storage.write(report1)
        storage.write(report2)

        storage.remove(ids: [report1.id])
        let remaining = storage.readAll()
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.id, report2.id)
    }

    func testNativeReporterRecordsErrorToStorage() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("crash-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let config = CrashReporterConfig(storageDirectory: tempDir)
        let reporter = NativeCrashReporter(config: config)
        await reporter.start()

        await reporter.recordError(TestError.sample, extra: ["ctx": "test"])

        let reports = await reporter.pendingReports()
        XCTAssertEqual(reports.count, 1)
        XCTAssertEqual(reports.first?.type, .error)
        XCTAssertEqual(reports.first?.extra["ctx"], "test")
    }
}

private enum TestError: Error {
    case sample
    case a
    case b
    case c
}
