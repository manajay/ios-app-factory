import Foundation
import GRDB

/// GRDB-backed SQLite implementation of ``Database``.
public final class GRDBDatabase: Database, @unchecked Sendable {
    /// The underlying GRDB queue. Exposed for reactive extensions.
    let queue: DatabaseQueue

    /// Opens or creates a SQLite database at `path`.
    public init(path: String) throws {
        queue = try DatabaseQueue(path: path)
    }

    /// Wraps an existing GRDB queue, useful for shared app configurations.
    public init(queue: DatabaseQueue) {
        self.queue = queue
    }

    /// Creates an in-memory database suitable for tests and ephemeral caches.
    public static func inMemory() throws -> GRDBDatabase {
        try GRDBDatabase(path: ":memory:")
    }

    public func execute(
        _ sql: String,
        arguments: [SQLValue]
    ) async throws -> SQLExecuteResult {
        try await queue.write { db in
            try db.execute(sql: sql, arguments: StatementArguments(arguments.map(\.grdbValue)))
            return SQLExecuteResult(
                changes: Int(db.changesCount),
                lastInsertedRowID: db.lastInsertedRowID
            )
        }
    }

    public func fetchAll(
        _ sql: String,
        arguments: [SQLValue]
    ) async throws -> [SQLRow] {
        try await queue.read { db in
            let rows = try GRDB.Row.fetchAll(
                db,
                sql: sql,
                arguments: StatementArguments(arguments.map(\.grdbValue))
            )
            return rows.map { row in
                var values: [String: SQLValue] = [:]
                for column in row.columnNames {
                    let value: GRDB.DatabaseValue = row[column]
                    values[column] = SQLValue(grdbValue: value)
                }
                return SQLRow(values: values)
            }
        }
    }
}

private extension SQLValue {
    var grdbValue: GRDB.DatabaseValue {
        switch self {
        case .null:
            return .null
        case .integer(let value):
            return value.databaseValue
        case .real(let value):
            return value.databaseValue
        case .text(let value):
            return value.databaseValue
        case .blob(let value):
            return value.databaseValue
        case .bool(let value):
            return (value ? 1 : 0).databaseValue
        }
    }

    init(grdbValue: GRDB.DatabaseValue) {
        switch grdbValue.storage {
        case .null:
            self = .null
        case .int64(let value):
            self = .integer(value)
        case .double(let value):
            self = .real(value)
        case .string(let value):
            self = .text(value)
        case .blob(let value):
            self = .blob(value)
        }
    }
}
