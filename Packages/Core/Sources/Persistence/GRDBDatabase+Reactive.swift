import Foundation
import Combine
import GRDB
import ReactiveKit

// MARK: - GRDBDatabase + Reactive

extension GRDBDatabase {

    // MARK: - Combine Publisher

    /// Observe a database query reactively via Combine.
    ///
    /// The fetch closure runs inside a read transaction whenever tracked tables change.
    /// Uses GRDB's `ValueObservation` for efficient change detection.
    ///
    /// ```swift
    /// db.observe(tracking: ["conversations"]) { db in
    ///     try Conversation.fetchAll(db)
    /// }
    /// .receive(on: DispatchQueue.main)
    /// .sink { conversations in
    ///     self.updateUI(conversations)
    /// }
    /// .store(in: bag)
    /// ```
    public func publish<T>(
        tracking tables: [String],
        fetch: @escaping @Sendable (GRDB.Database) throws -> T
    ) -> AnyPublisher<T, Error> {
        let observation = ValueObservation.tracking(regions: tables.map(TableRegion.init)) { db -> T in
            try fetch(db)
        }
        return observation
            .publisher(in: queue)
            .eraseToAnyPublisher()
    }

    /// Observe a query that returns a single optional value.
    public func publishOne<T>(
        tracking tables: [String],
        fetch: @escaping @Sendable (GRDB.Database) throws -> T?
    ) -> AnyPublisher<T?, Error> {
        let observation = ValueObservation.tracking(regions: tables.map(TableRegion.init)) { db -> T? in
            try fetch(db)
        }
        return observation
            .publisher(in: queue)
            .eraseToAnyPublisher()
    }

    // MARK: - ReactiveKit Disposable

    /// Observe a database query using ReactiveKit's Disposable pattern.
    ///
    /// ```swift
    /// let disposable = db.observe(tracking: ["conversations"]) { db in
    ///     try Conversation.fetchAll(db)
    /// } onChange: { conversations in
    ///     self.updateUI(conversations)
    /// }
    /// // Later: disposable.dispose()
    /// ```
    @discardableResult
    public func observe<T>(
        tracking tables: [String],
        fetch: @escaping @Sendable (GRDB.Database) throws -> T,
        onError: ((Error) -> Void)? = nil,
        onChange: @escaping (T) -> Void
    ) -> Disposable {
        var subscriptions: [AnyCancellable] = []
        let cancellable = publish(tracking: tables, fetch: fetch)
            .sink(
                receiveCompletion: { completion in
                    if case .failure(let error) = completion {
                        onError?(error)
                    }
                },
                receiveValue: { onChange($0) }
            )
        subscriptions.append(cancellable)
        return AnonymousDisposable {
            subscriptions.forEach { $0.cancel() }
        }
    }

    // MARK: - Table Change Publisher

    /// Publisher that fires after every committed write, with the set of changed table names.
    ///
    /// Uses GRDB's `DatabaseRegionObservation` to track the entire database.
    /// Useful for cross-cutting concerns (logging, analytics) rather than per-query reactivity.
    public var tablesChangedPublisher: AnyPublisher<Set<String>, Never> {
        let observation = DatabaseRegionObservation(tracking: [.fullDatabase])
        return observation
            .publisher(in: queue)
            .map { _ -> Set<String> in
                ["database"]
            }
            .catch { _ in Empty<Set<String>, Never>() }
            .eraseToAnyPublisher()
    }
}

// MARK: - TableRegion

/// Wraps a table name as a `DatabaseRegionConvertible` for ValueObservation tracking.
private struct TableRegion: DatabaseRegionConvertible {
    let tableName: String

    init(_ tableName: String) {
        self.tableName = tableName
    }

    func databaseRegion(_ db: GRDB.Database) throws -> DatabaseRegion {
        try Table(tableName).databaseRegion(db)
    }
}
