import XCTest
import Combine
import GRDB
import ReactiveKit
@testable import Persistence

final class ReactivePersistenceTests: XCTestCase {

    var db: GRDBDatabase!
    var bag: DisposeBag!

    override func setUp() {
        super.setUp()
        bag = DisposeBag()
        db = try! GRDBDatabase.inMemory()

        // Create test tables via raw GRDB access
        try! db.transaction { db in
            try db.execute(sql: """
                CREATE TABLE items (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL)
            """)
            try db.execute(sql: """
                CREATE TABLE counters (id INTEGER PRIMARY KEY AUTOINCREMENT, value INTEGER NOT NULL DEFAULT 0)
            """)
        }
    }

    override func tearDown() {
        bag.cancelAll()
        super.tearDown()
    }

    // MARK: - Transaction Tests

    func testBasicTransaction() throws {
        try db.transaction { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
        }

        let names = try fetchNames()
        XCTAssertEqual(names, ["alpha"])
    }

    func testTransactionRollback() throws {
        try db.transaction { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
        }

        // This transaction fails on the second statement
        XCTAssertThrowsError(
            try db.transaction { db in
                try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["beta"])
                try db.execute(sql: "INVALID SQL")
            }
        )

        let names = try fetchNames()
        XCTAssertEqual(names, ["alpha"]) // beta was rolled back
    }

    func testTransactionReturnsValue() throws {
        let count = try db.transaction { db -> Int in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["beta"])
            return try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM items") ?? 0
        }

        XCTAssertEqual(count, 2)
    }

    func testTransactionTrackingChanges() throws {
        let result = try db.transactionTrackingChanges { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
            try db.execute(sql: "INSERT INTO counters (value) VALUES (?)", arguments: [42])
        }

        XCTAssertTrue(result.changedTables.contains("items"))
        XCTAssertTrue(result.changedTables.contains("counters"))
    }

    func testTransactionPostingChanges() throws {
        let expectation = XCTestExpectation(description: "notification received")
        var receivedTables: Set<String> = []

        let cancellable = GRDBDatabase.changesPosted()
            .sink { tables in
                receivedTables = tables
                expectation.fulfill()
            }

        try db.transactionPostingChanges { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
        }

        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(receivedTables.contains("items"))
        cancellable.cancel()
    }

    // MARK: - Reactive Query Tests

    func testObserveQuery() throws {
        let expectation = XCTestExpectation(description: "query observed")
        expectation.expectedFulfillmentCount = 2

        var allNames: [[String]] = []

        let disposable = db.observe(tracking: ["items"]) { db -> [String] in
            try String.fetchAll(db, sql: "SELECT name FROM items ORDER BY name")
        } onChange: { names in
            allNames.append(names)
            expectation.fulfill()
        }

        Thread.sleep(forTimeInterval: 0.1)

        try db.transaction { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
        }

        wait(for: [expectation], timeout: 2.0)
        disposable.dispose()

        XCTAssertEqual(allNames[0], []) // initial: empty
        XCTAssertEqual(allNames[1], ["alpha"]) // after insert
    }

    func testPublishQuery() throws {
        let expectation = XCTestExpectation(description: "publisher emits")
        expectation.expectedFulfillmentCount = 2

        var counts: [Int] = []

        let cancellable = db.publish(tracking: ["items"]) { db -> Int in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM items") ?? 0
        }
        .sink(
            receiveCompletion: { _ in },
            receiveValue: { count in
                counts.append(count)
                expectation.fulfill()
            }
        )

        Thread.sleep(forTimeInterval: 0.1)

        try db.transaction { db in
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["alpha"])
            try db.execute(sql: "INSERT INTO items (name) VALUES (?)", arguments: ["beta"])
        }

        wait(for: [expectation], timeout: 2.0)
        cancellable.cancel()

        XCTAssertEqual(counts[0], 0)
        XCTAssertEqual(counts[1], 2)
    }

    // MARK: - Diff Tests

    func testDiffNoChanges() {
        let diff = [1, 2, 3].diff(against: [1, 2, 3])
        XCTAssertFalse(diff.hasChanges)
    }

    func testDiffAllNew() {
        let diff = [1, 2, 3].diff(against: [4, 5, 6])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 3)
        XCTAssertEqual(diff.insertions.count, 3)
    }

    func testDiffInsertion() {
        let diff = [1, 3].diff(against: [1, 2, 3])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 0)
        XCTAssertEqual(diff.insertions.count, 1)
        XCTAssertEqual(diff.insertions[0].element, 2)
    }

    func testDiffDeletion() {
        let diff = [1, 2, 3].diff(against: [1, 3])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 1)
        XCTAssertEqual(diff.deletions[0].element, 2)
        XCTAssertEqual(diff.insertions.count, 0)
    }

    func testDiffMixed() {
        let diff = [1, 2, 3, 4].diff(against: [1, 3, 4, 5])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 1)
        XCTAssertEqual(diff.deletions[0].element, 2)
        XCTAssertEqual(diff.insertions.count, 1)
        XCTAssertEqual(diff.insertions[0].element, 5)
    }

    func testDiffEmptyToNonEmpty() {
        let diff: DiffResult<Int, Int> = [].diff(against: [1, 2, 3])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 0)
        XCTAssertEqual(diff.insertions.count, 3)
    }

    func testDiffNonEmptyToEmpty() {
        let diff = [1, 2, 3].diff(against: [])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions.count, 3)
        XCTAssertEqual(diff.insertions.count, 0)
    }

    func testDiffStrings() {
        let diff = ["alpha", "beta", "gamma"].diff(against: ["alpha", "delta", "gamma"])
        XCTAssertTrue(diff.hasChanges)
        XCTAssertEqual(diff.deletions[0].element, "beta")
        XCTAssertEqual(diff.insertions[0].element, "delta")
    }

    func testHasChanged() {
        XCTAssertTrue([1, 2, 3].hasChanged(from: [1, 2, 4]))
        XCTAssertFalse([1, 2, 3].hasChanged(from: [1, 2, 3]))
    }

    // MARK: - Helpers

    private func fetchNames() throws -> [String] {
        var result: [String] = []
        var fetchError: Error?
        let sem = DispatchSemaphore(value: 0)
        Task {
            do {
                let rows = try await db.fetchAll("SELECT name FROM items ORDER BY name")
                result = rows.compactMap { row in
                    if case .text(let s) = row["name"] { return s }
                    return nil
                }
            } catch {
                fetchError = error
            }
            sem.signal()
        }
        sem.wait()
        if let e = fetchError { throw e }
        return result
    }
}
