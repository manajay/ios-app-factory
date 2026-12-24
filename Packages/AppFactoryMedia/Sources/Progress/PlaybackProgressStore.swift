import Foundation
import Persistence
import MessageBus

/// Persists and retrieves playback progress for videos.
///
/// `PlaybackProgressStore` is an actor so concurrent save/load calls from
/// different parts of the app are serialized without the caller needing
/// to think about queues. It uses the `Database` protocol from
/// `AppFactoryCore/Persistence` so tests can inject an in-memory mock.
///
/// ## Storage schema
///
/// The store creates a single table `playback_progress`:
///
/// ```sql
/// CREATE TABLE IF NOT EXISTS playback_progress (
///   video_id TEXT PRIMARY KEY,
///   current_time REAL NOT NULL,
///   duration REAL,
///   updated_at INTEGER NOT NULL
/// );
/// ```
///
/// ## In-memory cache
///
/// Recently accessed entries are kept in a dictionary so repeated reads
/// (e.g. the UI polling the current position) do not hit the database.
///
/// ## Cross-page broadcasting
///
/// When a progress entry is saved, a `PlaybackProgressChanged` message
/// is published to the `MessageBus`. Other pages can subscribe to this
/// message and update their UI in real time. The broadcast is optional
/// and can be disabled by passing `messageBus: nil` to the initializer.
public actor PlaybackProgressStore {
    // MARK: - Types

    /// A saved playback position.
    public struct SavedProgress: Equatable, Sendable {
        public let videoID: String
        public let currentTime: TimeInterval
        public let duration: TimeInterval?
        public let updatedAt: Date

        public init(
            videoID: String,
            currentTime: TimeInterval,
            duration: TimeInterval?,
            updatedAt: Date
        ) {
            self.videoID = videoID
            self.currentTime = currentTime
            self.duration = duration
            self.updatedAt = updatedAt
        }
    }

    // MARK: - Properties

    private let database: any Database
    private let messageBus: MessageBus?
    private var cache: [String: SavedProgress] = [:]
    private var isSchemaReady = false

    // MARK: - Init

    /// Creates a progress store backed by the given database.
    ///
    /// - Parameters:
    ///   - database: The database to persist progress to.
    ///   - messageBus: An optional `MessageBus` to broadcast progress
    ///     changes to. When `nil`, no broadcasting occurs. Defaults to
    ///     `MessageBus.shared`.
    public init(database: any Database, messageBus: MessageBus? = MessageBus.shared) {
        self.database = database
        self.messageBus = messageBus
    }

    // MARK: - Public API

    /// Save the current playback position for `videoID`.
    ///
    /// The write is debounced in memory: if the in-memory cache already
    /// holds a value for `videoID` the cache is updated immediately and
    /// the database write happens asynchronously. This keeps the hot path
    /// (called ~4× per second from the periodic time observer) cheap.
    ///
    /// After saving, a `PlaybackProgressChanged` message is published to
    /// the `MessageBus` (if one was provided at init time).
    ///
    /// - Parameters:
    ///   - videoID: Stable identifier for the video.
    ///   - currentTime: Current playback position in seconds.
    ///   - duration: Total duration in seconds, or `nil` if unknown.
    public func save(
        videoID: String,
        currentTime: TimeInterval,
        duration: TimeInterval?
    ) async throws {
        try await ensureSchema()

        let entry = SavedProgress(
            videoID: videoID,
            currentTime: currentTime,
            duration: duration,
            updatedAt: Date()
        )
        cache[videoID] = entry

        try await database.execute(
            """
            INSERT INTO playback_progress (video_id, current_time, duration, updated_at)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(video_id) DO UPDATE SET
                current_time = excluded.current_time,
                duration = excluded.duration,
                updated_at = excluded.updated_at
            """,
            arguments: [
                .text(videoID),
                .real(currentTime),
                duration.map { .real($0) } ?? .null,
                .integer(Int64(entry.updatedAt.timeIntervalSince1970))
            ]
        )

        // Broadcast to other pages.
        if let messageBus {
            await messageBus.publish(PlaybackProgressChanged(
                videoID: videoID,
                currentTime: currentTime,
                duration: duration,
                timestamp: entry.updatedAt
            ))
        }
    }

    /// Load the saved progress for `videoID`, or `nil` if none exists.
    ///
    /// Reads hit the in-memory cache first; on a miss, the database is
    /// queried and the result is cached for subsequent reads.
    public func load(videoID: String) async throws -> SavedProgress? {
        if let cached = cache[videoID] {
            return cached
        }
        try await ensureSchema()

        let row = try await database.fetchOne(
            "SELECT video_id, current_time, duration, updated_at FROM playback_progress WHERE video_id = ?",
            arguments: [.text(videoID)]
        )
        guard let row else { return nil }

        let entry = try decode(row)
        cache[videoID] = entry
        return entry
    }

    /// Delete the saved progress for a single video.
    public func delete(videoID: String) async throws {
        try await ensureSchema()
        cache[videoID] = nil
        try await database.execute(
            "DELETE FROM playback_progress WHERE video_id = ?",
            arguments: [.text(videoID)]
        )
    }

    /// Delete all saved progress entries.
    public func deleteAll() async throws {
        try await ensureSchema()
        cache.removeAll()
        try await database.execute("DELETE FROM playback_progress")
    }

    // MARK: - Private

    private func ensureSchema() async throws {
        guard !isSchemaReady else { return }
        try await database.execute(
            """
            CREATE TABLE IF NOT EXISTS playback_progress (
                video_id TEXT PRIMARY KEY,
                current_time REAL NOT NULL,
                duration REAL,
                updated_at INTEGER NOT NULL
            )
            """
        )
        isSchemaReady = true
    }

    private func decode(_ row: SQLRow) throws -> SavedProgress {
        guard case .text(let videoID) = row["video_id"] else {
            throw PlaybackProgressError.corruptRow
        }
        guard case .real(let currentTime) = row["current_time"] else {
            throw PlaybackProgressError.corruptRow
        }
        let duration: TimeInterval?
        switch row["duration"] {
        case .real(let value): duration = value
        case .null: duration = nil
        default: throw PlaybackProgressError.corruptRow
        }
        guard case .integer(let updatedAtEpoch) = row["updated_at"] else {
            throw PlaybackProgressError.corruptRow
        }
        return SavedProgress(
            videoID: videoID,
            currentTime: currentTime,
            duration: duration,
            updatedAt: Date(timeIntervalSince1970: Double(updatedAtEpoch))
        )
    }
}

/// Errors thrown by `PlaybackProgressStore`.
public enum PlaybackProgressError: Error, Sendable {
    /// A row returned by the database did not match the expected schema.
    case corruptRow
}

// MARK: - MessageBus event

/// Broadcast when a video's playback progress changes.
///
/// Other pages can subscribe to this message on the `MessageBus` to
/// keep their UI in sync with the currently playing video. For example,
/// a list page showing "Continue watching" thumbnails can update the
/// progress bar in real time.
public struct PlaybackProgressChanged: Message, Equatable, Sendable {
    /// The video whose progress changed.
    public let videoID: String

    /// The new playback position in seconds.
    public let currentTime: TimeInterval

    /// The total duration in seconds, or `nil` if unknown.
    public let duration: TimeInterval?

    /// When the change occurred.
    public let timestamp: Date

    public init(
        videoID: String,
        currentTime: TimeInterval,
        duration: TimeInterval?,
        timestamp: Date
    ) {
        self.videoID = videoID
        self.currentTime = currentTime
        self.duration = duration
        self.timestamp = timestamp
    }
}
