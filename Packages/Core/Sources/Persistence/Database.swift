import Foundation

/// A SQLite-compatible typed bind value. Using this enum keeps the public
/// database protocol independent from GRDB's argument types.
public enum SQLValue: Equatable, Sendable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
    case bool(Bool)
}

/// A column-keyed database row.
public struct SQLRow: Equatable, Sendable {
    public let values: [String: SQLValue]

    public init(values: [String: SQLValue]) {
        self.values = values
    }

    public subscript(column: String) -> SQLValue? {
        values[column]
    }
}

/// Metadata returned by an INSERT, UPDATE, or DELETE statement.
public struct SQLExecuteResult: Equatable, Sendable {
    public let changes: Int
    public let lastInsertedRowID: Int64

    public init(changes: Int, lastInsertedRowID: Int64) {
        self.changes = changes
        self.lastInsertedRowID = lastInsertedRowID
    }
}

/// Async SQL database interface. Mock implementations can replace GRDB in
/// tests, while applications can use raw SQL without depending on GRDB types.
public protocol Database: Sendable {
    @discardableResult
    func execute(_ sql: String, arguments: [SQLValue]) async throws -> SQLExecuteResult

    func fetchAll(_ sql: String, arguments: [SQLValue]) async throws -> [SQLRow]
}

public extension Database {
    @discardableResult
    func execute(_ sql: String) async throws -> SQLExecuteResult {
        try await execute(sql, arguments: [])
    }

    func fetchAll(_ sql: String) async throws -> [SQLRow] {
        try await fetchAll(sql, arguments: [])
    }

    func fetchOne(_ sql: String, arguments: [SQLValue] = []) async throws -> SQLRow? {
        try await fetchAll(sql, arguments: arguments).first
    }
}
