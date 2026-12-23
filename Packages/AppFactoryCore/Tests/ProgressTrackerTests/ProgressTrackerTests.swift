import XCTest
@testable import ProgressTracker

final class ProgressTrackerTests: XCTestCase {

    // MARK: - ProgressEntry

    func testProgressEntryFractionCompleted() {
        let entry = ProgressEntry<String>(id: "test", completedSteps: 5, totalSteps: 10)
        XCTAssertEqual(entry.fractionCompleted, 0.5)
    }

    func testProgressEntryIsCompleted() {
        let entry = ProgressEntry<String>(id: "test", completedSteps: 10, totalSteps: 10)
        XCTAssertTrue(entry.isCompleted)

        let incomplete = ProgressEntry<String>(id: "test", completedSteps: 5, totalSteps: 10)
        XCTAssertFalse(incomplete.isCompleted)
    }

    func testProgressEntryZeroSteps() {
        let entry = ProgressEntry<String>(id: "test", completedSteps: 0, totalSteps: 0)
        XCTAssertEqual(entry.fractionCompleted, 0)
    }

    // MARK: - InMemoryProgressTracker

    func testStartCreatesEntry() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 5)

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertNotNil(entry)
        XCTAssertEqual(entry?.totalSteps, 5)
        XCTAssertEqual(entry?.completedSteps, 0)
    }

    func testAdvanceIncreasesProgress() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 5)
        await tracker.advance(id: "lesson-1")
        await tracker.advance(id: "lesson-1")

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertEqual(entry?.completedSteps, 2)
    }

    func testAdvanceByMultipleSteps() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 10)
        await tracker.advance(id: "lesson-1", by: 5)

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertEqual(entry?.completedSteps, 5)
    }

    func testAdvanceDoesNotExceedTotal() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 3)
        await tracker.advance(id: "lesson-1", by: 10)

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertEqual(entry?.completedSteps, 3)
        XCTAssertEqual(entry?.fractionCompleted, 1.0)
    }

    func testUpdateSetsCompletedSteps() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 10)
        await tracker.update(id: "lesson-1", completedSteps: 7, metadata: ["note": "reviewed"])

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertEqual(entry?.completedSteps, 7)
        XCTAssertEqual(entry?.metadata["note"], "reviewed")
    }

    func testUpdateClampsNegativeValues() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 10)
        await tracker.update(id: "lesson-1", completedSteps: -5, metadata: [:])

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertEqual(entry?.completedSteps, 0)
    }

    func testAllEntries() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "a", totalSteps: 5)
        await tracker.start(id: "b", totalSteps: 10)
        await tracker.start(id: "c", totalSteps: 3)

        let all = await tracker.allEntries()
        XCTAssertEqual(all.count, 3)
    }

    func testRemoveEntry() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "lesson-1", totalSteps: 5)
        await tracker.remove(id: "lesson-1")

        let entry = await tracker.entry(for: "lesson-1")
        XCTAssertNil(entry)
    }

    func testRemoveAll() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.start(id: "a", totalSteps: 5)
        await tracker.start(id: "b", totalSteps: 10)
        await tracker.removeAll()

        let all = await tracker.allEntries()
        XCTAssertEqual(all.count, 0)
    }

    func testAdvanceNonExistentEntryDoesNothing() async {
        let tracker = InMemoryProgressTracker<String>()
        await tracker.advance(id: "nonexistent")
        let entry = await tracker.entry(for: "nonexistent")
        XCTAssertNil(entry)
    }

    // MARK: - Integer ID

    func testIntegerIDProgressTracker() async {
        let tracker = InMemoryProgressTracker<Int>()
        await tracker.start(id: 42, totalSteps: 10)
        await tracker.advance(id: 42, by: 3)

        let entry = await tracker.entry(for: 42)
        XCTAssertEqual(entry?.id, 42)
        XCTAssertEqual(entry?.completedSteps, 3)
    }
}
