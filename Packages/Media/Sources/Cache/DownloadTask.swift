import Foundation

/// Priority levels for download/upload tasks.
///
/// Higher priority tasks are dequeued first. A `.high` task will not be
/// blocked by queued `.low` tasks.
public enum MediaTaskPriority: Int, Comparable, Sendable, Codable {
    case low = 0
    case normal = 1
    case high = 2

    public static func < (lhs: MediaTaskPriority, rhs: MediaTaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// State of a media download/upload task.
public enum MediaTaskState: Equatable, Sendable {
    case waiting
    case downloading(progress: Double)
    case paused(progress: Double)
    case completed(localURL: URL)
    case failed(error: String)
    case cancelled
}

/// A unique identifier for a media resource.
public struct MediaResourceID: Hashable, Sendable, Codable {
    /// The original remote URL.
    public let sourceURL: URL
    /// Optional content hash for deduplication.
    public let contentHash: String?

    public init(sourceURL: URL, contentHash: String? = nil) {
        self.sourceURL = sourceURL
        self.contentHash = contentHash
    }
}

/// Describes a media download task.
public struct DownloadTask: Identifiable, Sendable {
    public let id: UUID
    public let resource: MediaResourceID
    public let priority: MediaTaskPriority
    public let totalBytes: Int64

    /// Byte ranges that have already been downloaded (for resume).
    public var completedRanges: [ClosedRange<Int64>]

    /// Current state.
    public var state: MediaTaskState

    public init(
        id: UUID = UUID(),
        resource: MediaResourceID,
        priority: MediaTaskPriority = .normal,
        totalBytes: Int64 = 0,
        completedRanges: [ClosedRange<Int64>] = []
    ) {
        self.id = id
        self.resource = resource
        self.priority = priority
        self.totalBytes = totalBytes
        self.completedRanges = completedRanges
        self.state = .waiting
    }

    /// Total bytes downloaded so far.
    public var downloadedBytes: Int64 {
        completedRanges.reduce(0) { $0 + ($1.upperBound - $1.lowerBound + 1) }
    }

    /// Current progress (0.0 to 1.0).
    public var progress: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(downloadedBytes) / Double(totalBytes)
    }

    /// Whether the download is fully complete.
    public var isComplete: Bool {
        totalBytes > 0 && downloadedBytes >= totalBytes
    }
}
