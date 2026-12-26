import Foundation
import GRDB
import JavaScriptCore
import FlexRuntime

/// Errors that can occur during database operations.
public enum DatabaseBridgeError: Error, Sendable {
    case queryFailed(String)
    case migrationFailed(String)
    case invalidSQL(String)
}

/// Bridge API for database operations using GRDB.
///
/// Provides JavaScript-callable methods for SQL queries, execution, and migrations.
///
/// TypeScript interface:
/// ```typescript
/// interface DatabaseAPI {
///   query(sql: string, params?: any[]): Promise<any[]>;
///   execute(sql: string, params?: any[]): Promise<void>;
///   migrate(schema: { version: number; up: string }): Promise<void>;
/// }
/// ```
public final class DatabaseBridge: @unchecked Sendable {
    /// The underlying GRDB database queue.
    private let queue: DatabaseQueue

    /// Creates a new DatabaseBridge with the given database path.
    ///
    /// - Parameter path: The path to the SQLite database file.
    /// - Throws: An error if the database cannot be opened.
    public init(path: String) throws {
        self.queue = try DatabaseQueue(path: path)
    }

    /// Creates a new DatabaseBridge with an in-memory database.
    ///
    /// - Returns: A new DatabaseBridge instance.
    /// - Throws: An error if the database cannot be created.
    public static func inMemory() throws -> DatabaseBridge {
        return try DatabaseBridge(path: ":memory:")
    }

    /// Creates a new DatabaseBridge wrapping an existing DatabaseQueue.
    ///
    /// - Parameter queue: The GRDB DatabaseQueue to use.
    public init(queue: DatabaseQueue) {
        self.queue = queue
    }

    /// Executes a SQL query and returns the results as an array of dictionaries.
    ///
    /// - Parameters:
    ///   - sql: The SQL query to execute.
    ///   - params: Optional parameters for the query.
    /// - Returns: An array of dictionaries representing the result rows.
    public func query(sql: String, params: [Any]?) async throws -> [[String: Any]] {
        return try await queue.read { db in
            let arguments = Self.convertParams(params)
            let rows = try Row.fetchAll(db, sql: sql, arguments: arguments)
            return rows.map { row in
                var dict: [String: Any] = [:]
                for (column, value) in row {
                    dict[column] = Self.convertToSwiftValue(value)
                }
                return dict
            }
        }
    }

    /// Executes a SQL statement (INSERT, UPDATE, DELETE, etc.).
    ///
    /// - Parameters:
    ///   - sql: The SQL statement to execute.
    ///   - params: Optional parameters for the statement.
    public func execute(sql: String, params: [Any]?) async throws {
        try await queue.write { db in
            let arguments = Self.convertParams(params)
            try db.execute(sql: sql, arguments: arguments)
        }
    }

    /// Runs a database migration.
    ///
    /// - Parameters:
    ///   - version: The target schema version.
    ///   - up: The SQL to execute for the migration.
    public func migrate(version: Int, up: String) async throws {
        try await queue.write { db in
            // Create migrations table if needed
            try db.execute(sql: """
                CREATE TABLE IF NOT EXISTS _flexkit_migrations (
                    version INTEGER PRIMARY KEY,
                    applied_at TEXT NOT NULL DEFAULT (datetime('now'))
                )
            """)

            // Check if already applied
            let applied = try Int.fetchOne(
                db,
                sql: "SELECT COUNT(*) FROM _flexkit_migrations WHERE version = ?",
                arguments: [version]
            ) ?? 0

            if applied > 0 {
                return // Already applied
            }

            // Execute migration
            try db.execute(sql: up)

            // Record migration
            try db.execute(
                sql: "INSERT INTO _flexkit_migrations (version) VALUES (?)",
                arguments: [version]
            )
        }
    }

    /// Registers the Database bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        // FlexKit.Database.query(sql, params)
        runtime.register(at: "FlexKit.Database.query") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let sql = args[0] as? String ?? ""
            let params = args.count > 1 ? args[1] as? [Any] : nil

            // Return a Promise
            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let result = try await self.query(sql: sql, params: params)
                        resolve(result)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.Database.execute(sql, params)
        runtime.register(at: "FlexKit.Database.execute") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let sql = args[0] as? String ?? ""
            let params = args.count > 1 ? args[1] as? [Any] : nil

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        try await self.execute(sql: sql, params: params)
                        resolve(nil)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.Database.migrate(version, up)
        runtime.register(at: "FlexKit.Database.migrate") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let version = args[0] as? Int ?? 0
            let up = args[1] as? String ?? ""

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        try await self.migrate(version: version, up: up)
                        resolve(nil)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - Private

    private static func convertParams(_ params: [Any]?) -> StatementArguments {
        guard let params = params else { return [] }
        return StatementArguments(params.map { param -> DatabaseValueConvertible in
            switch param {
            case let int as Int:
                return int
            case let double as Double:
                return double
            case let string as String:
                return string
            case let bool as Bool:
                return bool ? 1 : 0
            case is NSNull:
                return DatabaseValue.null
            default:
                return String(describing: param)
            }
        })
    }

    private static func convertToSwiftValue(_ value: Any?) -> Any? {
        guard let value = value else { return nil }
        if value is NSNull { return nil }

        // Handle GRDB's DatabaseValue type
        if let dbValue = value as? GRDB.DatabaseValue {
            switch dbValue.storage {
            case .null:
                return nil
            case .int64(let int64):
                return int64
            case .double(let double):
                return double
            case .string(let string):
                return string
            case .blob(let data):
                return data
            }
        }

        return value
    }

    private func createPromise(
        in context: JSContext,
        executor: @escaping (@escaping (Any?) -> Void, @escaping (String) -> Void) -> Void
    ) -> JSValue {
        let promiseConstructor = context.objectForKeyedSubscript("Promise")
        let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
            executor(
                { value in
                    if let value = value {
                        _ = resolve.call(withArguments: [JSValue.from(value, in: context)])
                    } else {
                        _ = resolve.call(withArguments: [JSValue(nullIn: context)])
                    }
                },
                { error in
                    _ = reject.call(withArguments: [JSValue(object: error, in: context)])
                }
            )
        }
        return promiseConstructor?.construct(withArguments: [executorBlock]) ?? JSValue(nullIn: context)
    }
}
