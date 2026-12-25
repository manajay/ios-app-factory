import Foundation

/// Represents a recorded video segment.
public struct VideoSegment: Identifiable, Equatable, Sendable {
    /// Unique identifier.
    public let id: String

    /// URL to the segment file.
    public let url: URL

    /// Duration in seconds.
    public let duration: TimeInterval

    /// Start timestamp (when recording began).
    public let startTime: Date

    /// Whether this segment is marked as deleted/rejected.
    public var isDeleted: Bool

    /// Segment index in the recording session.
    public let index: Int

    public init(
        id: String = UUID().uuidString,
        url: URL,
        duration: TimeInterval,
        startTime: Date = Date(),
        isDeleted: Bool = false,
        index: Int = 0
    ) {
        self.id = id
        self.url = url
        self.duration = duration
        self.startTime = startTime
        self.isDeleted = isDeleted
        self.index = index
    }
}

// MARK: - VideoSegmentCollection

/// Collection of video segments from a recording session.
public struct VideoSegmentCollection: Sendable {
    /// All recorded segments.
    public private(set) var segments: [VideoSegment]

    /// Total duration of all non-deleted segments.
    public var totalDuration: TimeInterval {
        segments.filter { !$0.isDeleted }.reduce(0) { $0 + $1.duration }
    }

    /// Active (non-deleted) segments.
    public var activeSegments: [VideoSegment] {
        segments.filter { !$0.isDeleted }
    }

    /// Number of active segments.
    public var count: Int {
        activeSegments.count
    }

    /// Whether there are no active segments.
    public var isEmpty: Bool {
        count == 0
    }

    public init(segments: [VideoSegment] = []) {
        self.segments = segments
    }

    /// Add a segment.
    public mutating func add(_ segment: VideoSegment) {
        segments.append(segment)
    }

    /// Remove segment by ID.
    @discardableResult
    public mutating func remove(id: String) -> VideoSegment? {
        guard let index = segments.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        var segment = segments[index]
        segment.isDeleted = true
        segments[index] = segment
        return segment
    }

    /// Remove the last segment (undo last recording).
    @discardableResult
    public mutating func removeLast() -> VideoSegment? {
        guard let lastActive = segments.lastIndex(where: { !$0.isDeleted }) else {
            return nil
        }
        segments[lastActive].isDeleted = true
        return segments[lastActive]
    }

    /// Clear all segments.
    public mutating func clear() {
        segments.removeAll()
    }

    /// Get segment by ID.
    public func segment(id: String) -> VideoSegment? {
        segments.first { $0.id == id }
    }
}
