import XCTest
@testable import Analytics

final class AnalyticsTests: XCTestCase {
    func testFlushUploadsEventsAndClearsQueue() async throws {
        let uploader = MockAnalyticsUploader()
        let tracker = BatchingAnalyticsTracker(batchSize: 10, uploader: uploader)

        await tracker.track(AnalyticsEvent(
            name: "screen_view",
            properties: ["screen": "home", "count": 2]
        ))
        await tracker.track(name: "tap")
        try await tracker.flush()

        let batches = await uploader.batches
        XCTAssertEqual(batches.count, 1)
        XCTAssertEqual(batches.first?.map(\.name), ["screen_view", "tap"])
        XCTAssertEqual(batches.first?.first?.properties["screen"], .string("home"))
        XCTAssertEqual(batches.first?.first?.properties["count"], .int(2))
        let pending = await tracker.pendingEventCount
        XCTAssertEqual(pending, 0)
    }

    func testFlushSplitsEventsIntoConfiguredBatches() async throws {
        let uploader = MockAnalyticsUploader()
        let tracker = BatchingAnalyticsTracker(batchSize: 2, uploader: uploader)

        for index in 0..<5 {
            await tracker.track(name: "event-\(index)")
        }
        try await tracker.flush()

        let batchSizes = await uploader.batches.map(\.count)
        XCTAssertEqual(batchSizes, [2, 2, 1])
    }

    func testFailedBatchRemainsQueuedAndCanBeRetried() async throws {
        let uploader = MockAnalyticsUploader()
        await uploader.setFailuresRemaining(1)
        let tracker = BatchingAnalyticsTracker(batchSize: 10, uploader: uploader)
        await tracker.track(name: "retry-me")

        do {
            try await tracker.flush()
            XCTFail("Expected upload failure")
        } catch is TestUploadError {}

        var pending = await tracker.pendingEventCount
        XCTAssertEqual(pending, 1)

        try await tracker.flush()
        pending = await tracker.pendingEventCount
        XCTAssertEqual(pending, 0)
        let uploadedNames = await uploader.batches.flatMap { $0.map(\.name) }
        XCTAssertEqual(uploadedNames, ["retry-me"])
    }

    func testEventJSONUsesScalarPropertyValues() throws {
        let event = AnalyticsEvent(name: "purchase", properties: [
            "price": 19.99,
            "count": 3,
            "paid": true,
            "note": .null
        ])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(event)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let properties = try XCTUnwrap(object["properties"] as? [String: Any])

        XCTAssertEqual(properties["price"] as? Double, 19.99)
        XCTAssertEqual(properties["count"] as? Int, 3)
        XCTAssertEqual(properties["paid"] as? Bool, true)
        XCTAssertTrue(properties["note"] is NSNull)
    }
}

private enum TestUploadError: Error { case failed }

private actor MockAnalyticsUploader: AnalyticsBatchUploader {
    private(set) var batches: [[AnalyticsEvent]] = []
    private var failuresRemaining = 0

    func setFailuresRemaining(_ count: Int) {
        failuresRemaining = count
    }

    func upload(_ events: [AnalyticsEvent]) async throws {
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw TestUploadError.failed
        }
        batches.append(events)
    }
}
