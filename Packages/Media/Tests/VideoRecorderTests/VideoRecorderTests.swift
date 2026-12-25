import XCTest
@testable import VideoRecorder

// MARK: - VideoSegment Tests (platform-independent)

final class VideoSegmentTests: XCTestCase {

    func testSegmentCreation() {
        let url = URL(fileURLWithPath: "/tmp/test.mp4")
        let segment = VideoSegment(url: url, duration: 5.0)

        XCTAssertEqual(segment.url, url)
        XCTAssertEqual(segment.duration, 5.0)
        XCTAssertFalse(segment.isDeleted)
    }

    func testSegmentEquality() {
        let url = URL(fileURLWithPath: "/tmp/test.mp4")
        let segment1 = VideoSegment(id: "1", url: url, duration: 5.0)
        let segment2 = VideoSegment(id: "1", url: url, duration: 5.0)

        XCTAssertEqual(segment1, segment2)
    }
}

// MARK: - VideoSegmentCollection Tests

final class VideoSegmentCollectionTests: XCTestCase {

    func testEmptyCollection() {
        let collection = VideoSegmentCollection()
        XCTAssertEqual(collection.count, 0)
        XCTAssertEqual(collection.totalDuration, 0)
        XCTAssertTrue(collection.activeSegments.isEmpty)
    }

    func testAddSegment() {
        var collection = VideoSegmentCollection()
        let segment = VideoSegment(url: URL(fileURLWithPath: "/tmp/test1.mp4"), duration: 5.0, index: 0)
        collection.add(segment)

        XCTAssertEqual(collection.count, 1)
        XCTAssertEqual(collection.totalDuration, 5.0)
    }

    func testTotalDuration() {
        var collection = VideoSegmentCollection()
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0))
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/2.mp4"), duration: 5.0, index: 1))
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/3.mp4"), duration: 2.0, index: 2))

        XCTAssertEqual(collection.totalDuration, 10.0)
    }

    func testRemoveById() {
        var collection = VideoSegmentCollection()
        let segment1 = VideoSegment(id: "1", url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0)
        let segment2 = VideoSegment(id: "2", url: URL(fileURLWithPath: "/tmp/2.mp4"), duration: 5.0, index: 1)
        collection.add(segment1)
        collection.add(segment2)

        let removed = collection.remove(id: "1")
        XCTAssertNotNil(removed)
        XCTAssertEqual(collection.count, 1)
        XCTAssertEqual(collection.totalDuration, 5.0)
    }

    func testRemoveLast() {
        var collection = VideoSegmentCollection()
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0))
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/2.mp4"), duration: 5.0, index: 1))

        let removed = collection.removeLast()
        XCTAssertNotNil(removed)
        XCTAssertEqual(removed?.duration, 5.0)
        XCTAssertEqual(collection.count, 1)
    }

    func testRemoveLastEmpty() {
        var collection = VideoSegmentCollection()
        let removed = collection.removeLast()
        XCTAssertNil(removed)
    }

    func testClear() {
        var collection = VideoSegmentCollection()
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0))
        collection.add(VideoSegment(url: URL(fileURLWithPath: "/tmp/2.mp4"), duration: 5.0, index: 1))

        collection.clear()
        XCTAssertEqual(collection.count, 0)
        XCTAssertTrue(collection.segments.isEmpty)
    }

    func testGetSegmentById() {
        var collection = VideoSegmentCollection()
        let segment = VideoSegment(id: "test-id", url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0)
        collection.add(segment)

        let found = collection.segment(id: "test-id")
        XCTAssertNotNil(found)
        XCTAssertEqual(found?.id, "test-id")
    }

    func testGetSegmentByIdNotFound() {
        let collection = VideoSegmentCollection()
        let found = collection.segment(id: "nonexistent")
        XCTAssertNil(found)
    }

    func testActiveSegmentsExcludesDeleted() {
        var collection = VideoSegmentCollection()
        var segment1 = VideoSegment(id: "1", url: URL(fileURLWithPath: "/tmp/1.mp4"), duration: 3.0, index: 0)
        segment1.isDeleted = true
        let segment2 = VideoSegment(id: "2", url: URL(fileURLWithPath: "/tmp/2.mp4"), duration: 5.0, index: 1)

        collection.add(segment1)
        collection.add(segment2)

        XCTAssertEqual(collection.count, 1)
        XCTAssertEqual(collection.totalDuration, 5.0)
        XCTAssertEqual(collection.activeSegments.count, 1)
    }
}

// MARK: - RecorderConfiguration Tests

final class RecorderConfigurationTests: XCTestCase {

    func testDefaultConfiguration() {
        let config = RecorderConfiguration(outputDirectory: URL(fileURLWithPath: "/tmp"))

        XCTAssertEqual(config.preset.sessionPreset, .high)
        XCTAssertEqual(config.codec, .h264)
        XCTAssertEqual(config.videoBitrate, 6_000_000)
        XCTAssertEqual(config.audioBitrate, 128_000)
        XCTAssertEqual(config.frameRate, 30)
        XCTAssertTrue(config.recordAudio)
        XCTAssertEqual(config.preferredPosition, .back)
    }

    func testPresetDimensions() {
        XCTAssertEqual(RecorderConfiguration.Preset.low.dimensions.width, 192)
        XCTAssertEqual(RecorderConfiguration.Preset.medium.dimensions.width, 480)
        XCTAssertEqual(RecorderConfiguration.Preset.high.dimensions.width, 1280)
        XCTAssertEqual(RecorderConfiguration.Preset.fullHD.dimensions.width, 1920)
        XCTAssertEqual(RecorderConfiguration.Preset.ultraHD.dimensions.width, 3840)
    }

    func testCustomPreset() {
        let preset = RecorderConfiguration.Preset.custom(width: 800, height: 600)
        XCTAssertEqual(preset.dimensions.width, 800)
        XCTAssertEqual(preset.dimensions.height, 600)
    }
}

// MARK: - UIKit-specific Tests

#if canImport(UIKit)
import UIKit

@available(iOS 15.0, *)
final class CameraManagerTests: XCTestCase {

    func testInitialState() {
        let manager = CameraManager()
        XCTAssertEqual(manager.state, .inactive)
    }
}

@available(iOS 15.0, *)
final class VideoRecorderTests: XCTestCase {

    func testInitialState() {
        let config = RecorderConfiguration(outputDirectory: URL(fileURLWithPath: "/tmp"))
        let recorder = VideoRecorder(configuration: config)

        XCTAssertEqual(recorder.state, .idle)
        XCTAssertEqual(recorder.speed, 1.0)
        XCTAssertTrue(recorder.segments.segments.isEmpty)
    }

    func testSpeedControl() {
        let config = RecorderConfiguration(outputDirectory: URL(fileURLWithPath: "/tmp"))
        let recorder = VideoRecorder(configuration: config)

        recorder.setSpeed(2.0)
        XCTAssertEqual(recorder.speed, 2.0)

        recorder.setSpeed(0.5)
        XCTAssertEqual(recorder.speed, 0.5)
    }

    func testSpeedClamping() {
        let config = RecorderConfiguration(outputDirectory: URL(fileURLWithPath: "/tmp"))
        let recorder = VideoRecorder(configuration: config)

        recorder.setSpeed(0.1)  // Below minimum
        XCTAssertEqual(recorder.speed, 0.3)

        recorder.setSpeed(10.0)  // Above maximum
        XCTAssertEqual(recorder.speed, 3.0)
    }

    func testClearSegments() {
        let config = RecorderConfiguration(outputDirectory: URL(fileURLWithPath: "/tmp"))
        let recorder = VideoRecorder(configuration: config)

        recorder.clearSegments()
        XCTAssertTrue(recorder.segments.segments.isEmpty)
    }
}

#endif
