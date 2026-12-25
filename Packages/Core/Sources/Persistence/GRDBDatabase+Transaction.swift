import Foundation
import Combine
import GRDB
import ReactiveKit

// MARK: - GRDBDatabase + Transaction

extension GRDBDatabase {

    /// Execute a batch of writes atomically.
    ///
    /// All writes in the closure either succeed together or roll back entirely.
    /// After a successful commit, reactive observers (from `publish`/`observe`)
    /// are automatically notified by GRDB's ValueObservation.
    ///
    /// ```swift
    /// try db.transaction { db in
    ///     try db.execute(sql: "INSERT INTO messages ...")
    ///     try db.execute(sql: "UPDATE conversations SET lastMessage = ...")
    /// }
    /// ```
    public func transaction<T>(_ writes: @escaping (GRDB.Database) throws -> T) throws -> T {
        var result: T!
        try queue.write { db in
            result = try writes(db)
        }
        return result
    }

    /// Execute a batch of writes and return the set of changed table names.
    ///
    /// Uses a `TransactionObserver` to track exactly which tables were modified.
    ///
    /// ```swift
    /// let changes = try db.transactionTrackingChanges { db in
    ///     try Message(...).insert(db)
    ///     try conversation.update(db)
    /// }
    /// print(changes) // ["messages", "conversations"]
    /// ```
    public func transactionTrackingChanges<T>(
        _ writes: @escaping (GRDB.Database) throws -> T
    ) throws -> (result: T, changedTables: Set<String>) {
        var result: T!
        let observer = ChangeTracker()

        try queue.write { db in
            db.add(transactionObserver: observer)
            result = try writes(db)
        }

        return (result: result, changedTables: observer.changedTables)
    }

    /// Execute writes and post a notification with changed table names.
    ///
    /// Convenience that combines transaction + notification posting.
    /// Observers listening to `changesPosted` will receive the change set.
    public func transactionPostingChanges<T>(
        _ writes: @escaping (GRDB.Database) throws -> T,
        notificationName: Notification.Name = .databaseDidChange
    ) throws -> T {
        let tracker = ChangeTracker()
        var result: T!

        try queue.write { db in
            db.add(transactionObserver: tracker)
            result = try writes(db)
        }

        if !tracker.changedTables.isEmpty {
            NotificationCenter.default.post(
                name: notificationName,
                object: self,
                userInfo: ["changedTables": tracker.changedTables]
            )
        }

        return result
    }

    /// Observe database change notifications posted by `transactionPostingChanges`.
    public static func changesPosted(
        name: Notification.Name = .databaseDidChange
    ) -> AnyPublisher<Set<String>, Never> {
        NotificationCenter.default
            .publisher(for: name)
            .compactMap { notification -> Set<String>? in
                notification.userInfo?["changedTables"] as? Set<String>
            }
            .eraseToAnyPublisher()
    }
}

// MARK: - Notification.Name

extension Notification.Name {
    /// Posted by `GRDBDatabase.transactionPostingChanges` after a successful write.
    /// UserInfo contains `"changedTables": Set<String>`.
    public static let databaseDidChange = Notification.Name("GRDBDatabase.didChange")
}

// MARK: - ChangeTracker

/// Internal TransactionObserver that collects changed table names.
private final class ChangeTracker: TransactionObserver {
    var changedTables: Set<String> = []

    func observes(eventsOfKind eventKind: DatabaseEventKind) -> Bool {
        true // observe all tables
    }

    func databaseDidChange(with event: DatabaseEvent) {
        changedTables.insert(event.tableName)
    }

    func databaseDidCommit(_ db: GRDB.Database) {
        // Tables already collected during the transaction
    }

    func databaseDidRollback(_ db: GRDB.Database) {
        changedTables.removeAll()
    }
}
