import Foundation
import Combine

/// Configuration for the video preloader.
public struct PreloaderConfiguration: Sendable {
    /// Maximum number of concurrent downloads.
    public var maxConcurrentDownloads: Int

    /// Preload window size (how many videos ahead to preload).
    public var preloadWindow: Int

    /// Maximum disk cache size in bytes.
    public var maxDiskCacheSize: Int64

    /// Maximum memory cache size in bytes.
    public var maxMemoryCacheSize: Int

    /// Whether to preload on WiFi only.
    public var wifiOnly: Bool

    /// Cache directory URL.
    public var cacheDirectory: URL

    public init(cacheDirectory: URL) {
        self.cacheDirectory = cacheDirectory
        self.maxConcurrentDownloads = 3
        self.preloadWindow = 5
        self.maxDiskCacheSize = 500 * 1024 * 1024 // 500MB
        self.maxMemoryCacheSize = 100 * 1024 * 1024 // 100MB
        self.wifiOnly = false
    }
}

/// Video preloader with priority queue and cache coordination.
///
/// Usage:
/// ```swift
/// let preloader = VideoPreloader(configuration: config)
///
/// // Add videos to preload
/// preloader.preload(urls: [url1, url2, url3], priority: .high)
///
/// // Check if a video is cached
/// if let localURL = preloader.cachedURL(for: remoteURL) {
///     // Use local file
/// }
///
/// // Cancel preload
/// preloader.cancel(url: remoteURL)
/// ```
public final class VideoPreloader: @unchecked Sendable {

    // MARK: - Properties

    public let configuration: PreloaderConfiguration

    private let lock = NSLock()
    private let queue = PreloadPriorityQueue()
    private let stateSubject = CurrentValueSubject<PreloaderState, Never>(.idle)
    private var activeTasks: [String: PreloadTask] = [:]
    private var completedTasks: [String: PreloadTask] = [:]
    private var downloadTasks: [String: Task<Void, Never>] = [:]
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Publishers

    /// Preloader state publisher.
    public var statePublisher: AnyPublisher<PreloaderState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    /// Current preloader state.
    public var state: PreloaderState {
        stateSubject.value
    }

    /// Queued task count.
    public var queuedCount: Int {
        queue.count
    }

    /// Active task count.
    public var activeCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return activeTasks.count
    }

    /// Completed task count.
    public var completedCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return completedTasks.count
    }

    // MARK: - Initialization

    public init(configuration: PreloaderConfiguration) {
        self.configuration = configuration

        // Ensure cache directory exists
        try? FileManager.default.createDirectory(
            at: configuration.cacheDirectory,
            withIntermediateDirectories: true
        )
    }

    deinit {
        cancelAll()
    }

    // MARK: - Public API

    /// Add videos to the preload queue.
    public func preload(urls: [URL], priority: PreloadPriority = .normal, metadata: [URL: PreloadMetadata]? = nil) {
        for url in urls {
            // Skip if already queued or completed
            if queue.contains(id: url.absoluteString) {
                continue
            }
            if isCached(url: url) {
                continue
            }

            let task = PreloadTask(
                id: url.absoluteString,
                url: url,
                priority: priority,
                metadata: metadata?[url]
            )
            queue.enqueue(task)
        }

        processQueue()
    }

    /// Preload a single video.
    public func preload(url: URL, priority: PreloadPriority = .normal, metadata: PreloadMetadata? = nil) {
        if let metadata = metadata {
            preload(urls: [url], priority: priority, metadata: [url: metadata])
        } else {
            preload(urls: [url], priority: priority)
        }
    }

    /// Cancel preload for a specific URL.
    public func cancel(url: URL) {
        let id = url.absoluteString

        lock.lock()
        downloadTasks[id]?.cancel()
        downloadTasks.removeValue(forKey: id)
        activeTasks.removeValue(forKey: id)
        lock.unlock()

        _ = queue.remove(id: id)
    }

    /// Cancel all pending preloads.
    public func cancelAll() {
        lock.lock()
        for (_, task) in downloadTasks {
            task.cancel()
        }
        downloadTasks.removeAll()
        activeTasks.removeAll()
        lock.unlock()

        queue.clear()
        stateSubject.send(.idle)
    }

    /// Check if a URL is cached.
    public func isCached(url: URL) -> Bool {
        let cacheURL = cacheURL(for: url)
        return FileManager.default.fileExists(atPath: cacheURL.path)
    }

    /// Get the local cached URL for a remote URL.
    public func cachedURL(for remoteURL: URL) -> URL? {
        let cacheURL = cacheURL(for: remoteURL)
        if FileManager.default.fileExists(atPath: cacheURL.path) {
            return cacheURL
        }
        return nil
    }

    /// Get preload task for a URL.
    public func task(for url: URL) -> PreloadTask? {
        let id = url.absoluteString

        lock.lock()
        if let task = activeTasks[id] {
            lock.unlock()
            return task
        }
        if let task = completedTasks[id] {
            lock.unlock()
            return task
        }
        lock.unlock()

        return queue.allTasks.first { $0.id == id }
    }

    /// Clear the cache.
    public func clearCache() {
        try? FileManager.default.removeItem(at: configuration.cacheDirectory)
        try? FileManager.default.createDirectory(
            at: configuration.cacheDirectory,
            withIntermediateDirectories: true
        )

        lock.lock()
        completedTasks.removeAll()
        lock.unlock()
    }

    /// Get current disk cache size.
    public func cacheSize() -> Int64 {
        let fileManager = FileManager.default
        guard let files = fileManager.enumerator(atPath: configuration.cacheDirectory.path) else {
            return 0
        }

        var totalSize: Int64 = 0
        for file in files {
            if let fileName = file as? String {
                let filePath = configuration.cacheDirectory.appendingPathComponent(fileName).path
                if let attrs = try? fileManager.attributesOfItem(atPath: filePath),
                   let size = attrs[.size] as? Int64 {
                    totalSize += size
                }
            }
        }
        return totalSize
    }

    // MARK: - Private

    private func processQueue() {
        lock.lock()
        let canStartMore = activeTasks.count < configuration.maxConcurrentDownloads
        lock.unlock()

        guard canStartMore else { return }

        while let task = queue.dequeue() {
            lock.lock()
            let isActive = activeTasks[task.id] != nil
            let isCompleted = completedTasks[task.id] != nil
            lock.unlock()

            if isActive || isCompleted {
                continue
            }

            startDownload(task)

            lock.lock()
            let shouldStop = activeTasks.count >= configuration.maxConcurrentDownloads
            lock.unlock()

            if shouldStop {
                break
            }
        }

        updateState()
    }

    private func startDownload(_ task: PreloadTask) {
        lock.lock()
        activeTasks[task.id] = task
        task.updateState(.downloading(progress: 0))
        lock.unlock()

        let downloadTask = Task { [weak self] in
            guard let self = self else { return }

            do {
                let cacheURL = self.cacheURL(for: task.url)

                // Simulate download with progress
                let data = try await self.downloadData(from: task.url) { progress in
                    task.updateState(.downloading(progress: progress))
                }

                // Write to cache
                try data.write(to: cacheURL)

                self.lock.lock()
                task.localURL = cacheURL
                task.updateState(.completed)
                self.activeTasks.removeValue(forKey: task.id)
                self.completedTasks[task.id] = task
                self.lock.unlock()

                self.processQueue()
            } catch {
                if Task.isCancelled {
                    task.updateState(.cancelled)
                } else {
                    task.updateState(.failed(error.localizedDescription))
                }

                self.lock.lock()
                self.activeTasks.removeValue(forKey: task.id)
                self.lock.unlock()

                self.processQueue()
            }
        }

        lock.lock()
        downloadTasks[task.id] = downloadTask
        lock.unlock()
    }

    private func downloadData(from url: URL, progress: @escaping (Double) -> Void) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)

        if let httpResponse = response as? HTTPURLResponse,
           httpResponse.statusCode == 200 {
            progress(1.0)
            return data
        }

        throw PreloaderError.downloadFailed
    }

    private func cacheURL(for remoteURL: URL) -> URL {
        let filename = remoteURL.absoluteString.data(using: .utf8)!
            .base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .prefix(64)
        return configuration.cacheDirectory.appendingPathComponent(String(filename))
    }

    private func updateState() {
        lock.lock()
        let hasActive = !activeTasks.isEmpty
        let hasQueued = !queue.isEmpty
        lock.unlock()

        if hasActive {
            stateSubject.send(.preloading)
        } else if hasQueued {
            stateSubject.send(.idle)
        } else {
            stateSubject.send(.idle)
        }
    }
}

// MARK: - PreloaderState

/// Preloader state.
public enum PreloaderState: Sendable, Equatable {
    case idle
    case preloading
    case paused
    case error(String)
}

// MARK: - PreloaderError

/// Preloader errors.
public enum PreloaderError: Error, Equatable {
    case downloadFailed
    case cacheFull
    case invalidURL
    case cancelled
}
