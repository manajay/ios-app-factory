import Foundation
import Persistence
@testable import PlaybackProgress

/// In-memory `Database` implementation for tests.
///
/// Stores rows as dictionaries keyed by table name. Supports the subset
/// of SQL used by `PlaybackProgressStore`: CREATE TABLE, INSERT ... ON
/// CONFLICT DO UPDATE, SELECT ... WHERE, DELETE.
actor MockDatabase: Database {
    struct Table {
        var columns: [String] = []
        var rows: [[String: SQLValue]] = []
    }

    private var tables: [String: Table] = [:]

    /// The SQL statements that have been executed, in order. Useful for
    /// assertions in tests.
    private(set) var executedStatements: [String] = []

    /// Returns a snapshot of the executed statements.
    func getExecutedStatements() -> [String] {
        return executedStatements
    }

    nonisolated func execute(_ sql: String, arguments: [SQLValue]) async throws -> SQLExecuteResult {
        await doExecute(sql, arguments: arguments)
    }

    nonisolated func fetchAll(_ sql: String, arguments: [SQLValue]) async throws -> [SQLRow] {
        await doFetchAll(sql, arguments: arguments)
    }

    private func doExecute(_ sql: String, arguments: [SQLValue]) -> SQLExecuteResult {
        executedStatements.append(sql)
        let trimmed = sql.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if trimmed.hasPrefix("CREATE TABLE") {
            if let tableName = extractTableName(from: sql) {
                tables[tableName] = Table()
            }
            return SQLExecuteResult(changes: 0, lastInsertedRowID: 0)
        }

        if trimmed.hasPrefix("DELETE") {
            guard let tableName = extractTableName(from: sql) else {
                return SQLExecuteResult(changes: 0, lastInsertedRowID: 0)
            }
            if trimmed.contains("WHERE") {
                if case .text(let videoID) = arguments.first {
                    tables[tableName]?.rows.removeAll { row in
                        if case .text(let id) = row["video_id"] { return id == videoID }
                        return false
                    }
                }
            } else {
                tables[tableName]?.rows.removeAll()
            }
            return SQLExecuteResult(changes: 1, lastInsertedRowID: 0)
        }

        if trimmed.hasPrefix("INSERT") {
            guard let tableName = extractTableName(from: sql) else {
                return SQLExecuteResult(changes: 0, lastInsertedRowID: 0)
            }
            guard arguments.count >= 4,
                  case .text(let videoID) = arguments[0],
                  case .real(let currentTime) = arguments[1] else {
                return SQLExecuteResult(changes: 0, lastInsertedRowID: 0)
            }
            let duration = arguments[2]
            let updatedAt = arguments[3]

            let row: [String: SQLValue] = [
                "video_id": .text(videoID),
                "current_time": .real(currentTime),
                "duration": duration,
                "updated_at": updatedAt
            ]

            // Upsert: replace existing row with same video_id.
            if let idx = tables[tableName]?.rows.firstIndex(where: { r in
                if case .text(let id) = r["video_id"] { return id == videoID }
                return false
            }) {
                tables[tableName]?.rows[idx] = row
            } else {
                tables[tableName]?.rows.append(row)
            }
            return SQLExecuteResult(changes: 1, lastInsertedRowID: 1)
        }

        return SQLExecuteResult(changes: 0, lastInsertedRowID: 0)
    }

    private func doFetchAll(_ sql: String, arguments: [SQLValue]) -> [SQLRow] {
        executedStatements.append(sql)
        guard let tableName = extractTableName(from: sql) else { return [] }
        guard let table = tables[tableName] else { return [] }

        // If there is a WHERE clause, filter by video_id.
        if sql.uppercased().contains("WHERE"), case .text(let videoID) = arguments.first {
            return table.rows.compactMap { row in
                if case .text(let id) = row["video_id"], id == videoID {
                    return SQLRow(values: row)
                }
                return nil
            }
        }
        return table.rows.map { SQLRow(values: $0) }
    }

    private func extractTableName(from sql: String) -> String? {
        let upper = sql.uppercased()
        let markers = ["INTO", "FROM", "TABLE"]
        for marker in markers {
            if let range = upper.range(of: marker) {
                let after = sql[range.upperBound...]
                let token = after.trimmingCharacters(in: .whitespaces)
                    .components(separatedBy: CharacterSet(charactersIn: " (;\n"))
                    .first
                if let token, !token.isEmpty {
                    return token.lowercased()
                }
            }
        }
        return nil
    }
}
