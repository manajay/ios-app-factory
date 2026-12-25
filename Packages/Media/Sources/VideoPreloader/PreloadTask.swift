import Foundation

/// Priority level for preload tasks.
public enum PreloadPriority: Int, Comparable, Sendable {
    case low = 0
    case normal = 1
    case high = 2
    case critical = 3

    public static func < (lhs: PreloadPriority, rhs: PreloadPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// State of a preload task.
public enum PreloadState: Equatable, Sendable {
    case pending
    case downloading(progress: Double)
    case completed
    case failed(String)
    case cancelled
}

/// Represents a video preload task.
public final class PreloadTask: Identifiable, Sendable {
    /// Unique identifier.
    public let id: String

    /// Video URL to preload.
    public let url: URL

    /// Priority level.
    public let priority: PreloadPriority

    /// Video metadata (duration, size, etc.)
    public let metadata: PreloadMetadata?

    /// Current state.
    public private(set) var state: PreloadState = .pending

    /// Creation timestamp.
    public let createdAt: Date

    /// Local file URL if downloaded.
    public var localURL: URL?

    public init(
        id: String = UUID().uuidString,
        url: URL,
        priority: PreloadPriority = .normal,
        metadata: PreloadMetadata? = nil
    ) {
        self.id = id
        self.url = url
        self.priority = priority
        self.metadata = metadata
        self.createdAt = Date()
    }

    /// Update the task state.
    internal func updateState(_ newState: PreloadState) {
        state = newState
    }
}

// MARK: - VideoDimensions

/// Video dimensions.
public struct VideoDimensions: Sendable, Equatable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}

// MARK: - PreloadMetadata

/// Metadata for a preload task.
public struct PreloadMetadata: Sendable, Equatable {
    /// Video duration in seconds.
    public var duration: TimeInterval?

    /// Expected file size in bytes.
    public var fileSize: Int64?

    /// Video dimensions.
    public var dimensions: VideoDimensions?

    /// MIME type.
    public var mimeType: String?

    public init(
        duration: TimeInterval? = nil,
        fileSize: Int64? = nil,
        dimensions: VideoDimensions? = nil,
        mimeType: String? = nil
    ) {
        self.duration = duration
        self.fileSize = fileSize
        self.dimensions = dimensions
        self.mimeType = mimeType
    }
}

// MARK: - Comparable for PreloadTask

extension PreloadTask: Comparable {
    public static func == (lhs: PreloadTask, rhs: PreloadTask) -> Bool {
        lhs.id == rhs.id
    }

    public static func < (lhs: PreloadTask, rhs: PreloadTask) -> Bool {
        // Higher priority first, then earlier creation
        if lhs.priority != rhs.priority {
            return lhs.priority > rhs.priority
        }
        return lhs.createdAt < rhs.createdAt
    }
}
