import XCTest
@testable import Persistence

final class GRDBDatabaseTests: XCTestCase {
    func testInsertFetchUpdateAndDeleteWithTypedValues() async throws {
        let database = try GRDBDatabase.inMemory()

        try await database.execute("""
            CREATE TABLE users (
                id INTEGER PRIMARY KEY,
                name TEXT NOT NULL,
                score REAL NOT NULL
            )
            """)

        let insertion = try await database.execute(
            "INSERT INTO users (id, name, score) VALUES (?, ?, ?)",
            arguments: [.integer(7), .text("Ada"), .real(9.5)]
        )
        XCTAssertEqual(insertion.lastInsertedRowID, 7)
        XCTAssertEqual(insertion.changes, 1)

        let rows = try await database.fetchAll(
            "SELECT id, name, score FROM users WHERE id = ?",
            arguments: [.integer(7)]
        )
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0]["id"], .integer(7))
        XCTAssertEqual(rows[0]["name"], .text("Ada"))
        XCTAssertEqual(rows[0]["score"], .real(9.5))

        let updated = try await database.execute(
            "UPDATE users SET name = ? WHERE id = ?",
            arguments: [.text("Grace"), .integer(7)]
        )
        XCTAssertEqual(updated.changes, 1)
        let one = try await database.fetchOne("SELECT name FROM users WHERE id = 7")
        XCTAssertEqual(one?["name"], .text("Grace"))

        let deleted = try await database.execute("DELETE FROM users WHERE id = 7")
        XCTAssertEqual(deleted.changes, 1)
        let remaining = try await database.fetchAll("SELECT * FROM users")
        XCTAssertTrue(remaining.isEmpty)
    }

    func testConstraintErrorsArePropagated() async throws {
        let database = try GRDBDatabase.inMemory()
        try await database.execute("CREATE TABLE items (id INTEGER PRIMARY KEY)")
        try await database.execute("INSERT INTO items (id) VALUES (1)")

        do {
            try await database.execute("INSERT INTO items (id) VALUES (1)")
            XCTFail("Expected duplicate primary key failure")
        } catch {
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
    }
}
