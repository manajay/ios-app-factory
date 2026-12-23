import Foundation

/// Receives batches of events. Implementations can send JSON to an analytics
/// service or persist batches for a later retry.
public protocol AnalyticsBatchUploader: Sendable {
    func upload(_ events: [AnalyticsEvent]) async throws
}

/// Mockable tracking interface.
public protocol AnalyticsTracker {
    func track(_ event: AnalyticsEvent) async
    func flush() async throws
}

public extension AnalyticsTracker {
    func track(
        name: String,
        properties: [String: AnalyticsValue] = [:]
    ) async {
        await track(AnalyticsEvent(name: name, properties: properties))
    }
}

/// In-memory, batched tracker. Events are removed only after the uploader
/// returns successfully; a failed batch remains at the front of the queue.
public actor BatchingAnalyticsTracker: AnalyticsTracker {
    private let batchSize: Int
    private let uploader: AnalyticsBatchUploader
    private var queue: [AnalyticsEvent] = []
    private var isFlushing = false

    public init(batchSize: Int = 50, uploader: AnalyticsBatchUploader) {
        self.batchSize = max(1, batchSize)
        self.uploader = uploader
    }

    public var pendingEventCount: Int { queue.count }

    public func track(_ event: AnalyticsEvent) async {
        queue.append(event)
    }

    public func flush() async throws {
        // Tracking may continue across await boundaries, but concurrent flush
        // calls are coalesced into the active drain loop.
        guard !isFlushing else { return }
        isFlushing = true
        defer { isFlushing = false }

        while !queue.isEmpty {
            let batch = Array(queue.prefix(batchSize))
            try await uploader.upload(batch)
            queue.removeFirst(batch.count)
        }
    }

    /// Discards queued events without uploading them.
    public func removeAll() {
        queue.removeAll()
    }
}

public typealias AnalyticsUploader = AnalyticsBatchUploader
