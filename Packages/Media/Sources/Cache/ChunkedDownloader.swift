import Foundation

/// Downloads a file in parallel chunks with resume support.
///
/// The file is divided into fixed-size parts. Each part is downloaded as an
/// independent HTTP range request. Parts are downloaded concurrently (up to
/// `maxConcurrent` at a time). If the download is interrupted, completed
/// parts are tracked and the download can be resumed without re-fetching them.
///
/// ```swift
/// let downloader = ChunkedDownloader(
///     url: URL(string: "https://example.com/video.mp4")!,
///     destination: cacheURL,
///     partSize: 1024 * 256,   // 256 KB parts
///     maxConcurrent: 4
/// )
///
/// // Resume from a previous partial download
/// downloader.completedRanges = previousTask.completedRanges
///
/// try await downloader.start()
/// ```
public final class ChunkedDownloader: @unchecked Sendable {

    // MARK: - Configuration

    public let sourceURL: URL
    public let destinationURL: URL
    public let partSize: Int64
    public let maxConcurrent: Int

    // MARK: - State

    /// Byte ranges already downloaded. Set before `start()` to resume.
    public var completedRanges: [ClosedRange<Int64>] = []

    /// Called periodically with progress (0.0 to 1.0).
    public var onProgress: ((Double) -> Void)?

    /// Called when a part completes.
    public var onPartComplete: ((Int, ClosedRange<Int64>) -> Void)?

    /// Total file size (discovered via HEAD request or Content-Range header).
    public private(set) var totalBytes: Int64 = 0

    private let lock = NSLock()
    private var cancelled = false
    private var parts: [Part] = []

    // MARK: - Part

    struct Part {
        let index: Int
        let range: ClosedRange<Int64>
        var isComplete: Bool
    }

    // MARK: - Init

    /// - Parameters:
    ///   - sourceURL: Remote file URL.
    ///   - destinationURL: Local file path to write the complete file.
    ///   - partSize: Size of each chunk in bytes. Default 256 KB.
    ///   - maxConcurrent: Max parts to download in parallel. Default 4.
    public init(
        sourceURL: URL,
        destinationURL: URL,
        partSize: Int64 = 256 * 1024,
        maxConcurrent: Int = 4
    ) {
        self.sourceURL = sourceURL
        self.destinationURL = destinationURL
        self.partSize = max(partSize, 1024) // min 1 KB
        self.maxConcurrent = max(maxConcurrent, 1)
    }

    // MARK: - Public API

    /// Fetch the total file size via a HEAD request.
    public func fetchTotalSize() async throws -> Int64 {
        var request = URLRequest(url: sourceURL)
        request.httpMethod = "HEAD"
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200,
              httpResponse.expectedContentLength > 0 else {
            throw ChunkedDownloadError.sizeUnknown
        }
        totalBytes = httpResponse.expectedContentLength
        return totalBytes
    }

    /// Start the chunked download. Discovers file size, plans parts, and
    /// downloads them in parallel. Skips already-completed ranges.
    public func start() async throws {
        // Discover total size if unknown.
        if totalBytes == 0 {
            totalBytes = try await fetchTotalSize()
        }

        // Plan parts.
        parts = planParts(totalBytes: totalBytes, partSize: partSize)

        // Mark completed ranges.
        markCompletedRanges()

        // Ensure destination directory exists.
        let dir = destinationURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // Create empty destination file.
        if !FileManager.default.fileExists(atPath: destinationURL.path) {
            FileManager.default.createFile(atPath: destinationURL.path, contents: nil)
        }

        // Open file handle for writing.
        let fileHandle = try FileHandle(forWritingTo: destinationURL)
        defer { try? fileHandle.close() }

        // Download parts concurrently.
        try await downloadParts(fileHandle: fileHandle)

        // Truncate to actual size (in case of partial resume).
        try fileHandle.truncate(atOffset: UInt64(totalBytes))
    }

    /// Cancel the download. In-flight parts will complete but no new parts start.
    public func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    /// Current completed ranges (for persistence/resume).
    public var currentCompletedRanges: [ClosedRange<Int64>] {
        lock.lock()
        defer { lock.unlock() }
        return parts.filter(\.isComplete).map(\.range)
    }

    /// Current progress.
    public var currentProgress: Double {
        let downloaded = parts.filter(\.isComplete).reduce(Int64(0)) {
            $0 + ($1.range.upperBound - $1.range.lowerBound + 1)
        }
        guard totalBytes > 0 else { return 0 }
        return Double(downloaded) / Double(totalBytes)
    }

    // MARK: - Private

    private func planParts(totalBytes: Int64, partSize: Int64) -> [Part] {
        var result: [Part] = []
        var offset: Int64 = 0
        var index = 0
        while offset < totalBytes {
            let end = min(offset + partSize - 1, totalBytes - 1)
            result.append(Part(index: index, range: offset...end, isComplete: false))
            offset = end + 1
            index += 1
        }
        return result
    }

    private func markCompletedRanges() {
        for range in completedRanges {
            for i in parts.indices where parts[i].range == range {
                parts[i].isComplete = true
            }
        }
    }

    private func downloadParts(fileHandle: FileHandle) async throws {
        let remaining = parts.indices.filter { !parts[$0].isComplete }
        guard !remaining.isEmpty else { return }

        // Use a semaphore-like approach with TaskGroup.
        try await withThrowingTaskGroup(of: Void.self) { group in
            var activeCount = 0

            for partIndex in remaining {
                if activeCount >= maxConcurrent {
                    // Wait for one to finish.
                    try await group.next()
                    activeCount -= 1
                }

                lock.lock()
                let isCancelled = cancelled
                lock.unlock()
                guard !isCancelled else { break }

                let part = parts[partIndex]
                group.addTask { [weak self] in
                    try await self?.downloadPart(part, fileHandle: fileHandle)
                }
                activeCount += 1
            }

            // Wait for remaining tasks.
            while try await group.next() != nil {}
        }

        // Check if cancelled.
        lock.lock()
        let wasCancelled = cancelled
        lock.unlock()
        if wasCancelled {
            throw ChunkedDownloadError.cancelled
        }
    }

    private func downloadPart(_ part: Part, fileHandle: FileHandle) async throws {
        var request = URLRequest(url: sourceURL)
        request.setValue(
            "bytes=\(part.range.lowerBound)-\(part.range.upperBound)",
            forHTTPHeaderField: "Range"
        )

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ChunkedDownloadError.httpError(-1)
        }
        guard (200...299).contains(httpResponse.statusCode) || httpResponse.statusCode == 206 else {
            throw ChunkedDownloadError.httpError(httpResponse.statusCode)
        }

        // Write to file at the correct offset.
        try fileHandle.seek(toOffset: UInt64(part.range.lowerBound))
        try fileHandle.write(contentsOf: data)

        // Mark part as complete.
        lock.lock()
        parts[part.index].isComplete = true
        let progress = currentProgress
        let completedPart = parts[part.index]
        lock.unlock()

        onProgress?(progress)
        onPartComplete?(part.index, completedPart.range)
    }
}

// MARK: - Errors

public enum ChunkedDownloadError: Error, Equatable {
    case sizeUnknown
    case cancelled
    case httpError(Int)
}
