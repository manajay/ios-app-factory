import Foundation
import FlexRenderer
#if canImport(Combine)
import Combine
#endif

/// Errors that can occur during hot reload operations.
public enum HotReloadError: Error, LocalizedError, Sendable {
    /// The file to watch does not exist.
    case fileNotFound(String)
    /// The file could not be read.
    case readError(String)
    /// The file content could not be parsed as JSON IR.
    case parseError(String)
    /// The reload operation failed.
    case reloadError(String)
    /// File watching is not supported on this platform.
    case notSupported

    public var errorDescription: String? {
        switch self {
        case .fileNotFound(let path): return "File not found: \(path)"
        case .readError(let msg): return "Read error: \(msg)"
        case .parseError(let msg): return "Parse error: \(msg)"
        case .reloadError(let msg): return "Reload error: \(msg)"
        case .notSupported: return "File watching not supported on this platform"
        }
    }
}

/// A file watcher that uses `DispatchSource` to monitor file system changes.
///
/// On platforms where `DispatchSource.makeFileSystemObjectSource` is unavailable
/// the watcher falls back to a polling timer.
public final class FileWatcher: @unchecked Sendable {
    /// The file URL being watched.
    public let url: URL

    /// Callback invoked when the file changes.
    public var onChange: (() -> Void)?

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The dispatch source (when supported).
    private var source: DispatchSourceFileSystemObject?

    /// The file descriptor.
    private var fileDescriptor: Int32 = -1

    /// Fallback timer (when DispatchSource is unavailable).
    private var timer: DispatchSourceTimer?

    /// Last known modification date (for fallback polling).
    private var lastModification: Date?

    /// Creates a new file watcher for the given URL.
    public init(url: URL) {
        self.url = url
    }

    deinit {
        stop()
    }

    /// Starts watching the file for changes.
    public func start() throws {
        lock.lock()
        defer { lock.unlock() }

        let path = url.path
        guard FileManager.default.fileExists(atPath: path) else {
            throw HotReloadError.fileNotFound(path)
        }

        // Try DispatchSource first
        let fd = open(path, O_EVTONLY)
        guard fd >= 0 else {
            // Fall back to polling
            startPolling()
            return
        }
        fileDescriptor = fd

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .attrib],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            self?.onChange?()
        }
        source.setCancelHandler { [weak self] in
            guard let self = self else { return }
            if self.fileDescriptor >= 0 {
                close(self.fileDescriptor)
                self.fileDescriptor = -1
            }
        }
        source.resume()
        self.source = source
    }

    /// Stops watching the file.
    public func stop() {
        lock.lock()
        defer { lock.unlock() }

        source?.cancel()
        source = nil
        timer?.cancel()
        timer = nil
    }

    private func startPolling() {
        let queue = DispatchQueue.global(qos: .utility)
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 1.0, repeating: 1.0)
        timer.setEventHandler { [weak self] in
            guard let self = self else { return }
            let attrs = try? FileManager.default.attributesOfItem(atPath: self.url.path)
            let modDate = attrs?[.modificationDate] as? Date
            if modDate != self.lastModification {
                self.lastModification = modDate
                self.onChange?()
            }
        }
        timer.resume()
        self.timer = timer
    }
}

/// The hot reload engine that watches files and triggers UI updates.
///
/// Usage:
/// ```swift
/// let engine = HotReloadEngine()
/// engine.watch(path: "/path/to/component.json") {
///     // Reload UI
/// }
/// try await engine.reload(componentPath: "/path/to/component.json")
/// ```
public final class HotReloadEngine: @unchecked Sendable {
    /// Shared singleton instance.
    public static let shared = HotReloadEngine()

    /// Active file watchers, keyed by file path.
    private var watchers: [String: FileWatcher] = [:]

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The last known IR for each watched path.
    private var lastIR: [String: FlexKitIR] = [:]

    /// Callback invoked when a watched file changes and the IR is reloaded.
    public var onReload: ((String, IRDiff) -> Void)?

    /// Creates a new hot reload engine.
    public init() {}

    /// Watches a file for changes and invokes `onChange` when it is modified.
    ///
    /// - Parameters:
    ///   - path: The absolute path to the file to watch.
    ///   - onChange: Callback invoked when the file changes.
    /// - Throws: `HotReloadError` if the file does not exist.
    public func watch(path: String, onChange: @escaping () -> Void) throws {
        let url = URL(fileURLWithPath: path)
        let watcher = FileWatcher(url: url)
        watcher.onChange = { [weak self] in
            onChange()
            // Also trigger internal reload
            Task { [weak self] in
                _ = try? await self?.reload(componentPath: path)
            }
        }
        try watcher.start()

        lock.lock()
        watchers[path] = watcher
        lock.unlock()
    }

    /// Stops watching a file.
    ///
    /// - Parameter path: The absolute path to the file to stop watching.
    public func unwatch(path: String) {
        lock.lock()
        let watcher = watchers.removeValue(forKey: path)
        lastIR.removeValue(forKey: path)
        lock.unlock()
        watcher?.stop()
    }

    /// Stops watching all files.
    public func unwatchAll() {
        lock.lock()
        let allWatchers = watchers
        watchers.removeAll()
        lastIR.removeAll()
        lock.unlock()
        for (_, watcher) in allWatchers {
            watcher.stop()
        }
    }

    /// Reloads a component from the given path, computing a diff against the
    /// previous version and invoking `onReload` if the IR changed.
    ///
    /// - Parameter componentPath: The absolute path to the JSON IR file.
    /// - Returns: The computed `IRDiff` (empty if nothing changed).
    /// - Throws: `HotReloadError` if reading or parsing fails.
    public func reload(componentPath: String) async throws -> IRDiff {
        let url = URL(fileURLWithPath: componentPath)
        let content: String
        do {
            content = try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw HotReloadError.readError(error.localizedDescription)
        }

        let newIR: FlexKitIR
        do {
            let data = Data(content.utf8)
            newIR = try JSONDecoder().decode(FlexKitIR.self, from: data)
        } catch {
            throw HotReloadError.parseError(error.localizedDescription)
        }

        lock.lock()
        let oldIR = lastIR[componentPath]
        lastIR[componentPath] = newIR
        lock.unlock()

        let diff: IRDiff
        if let oldIR = oldIR {
            diff = IRDiffer.diff(old: oldIR, new: newIR)
        } else {
            // First load: everything is "added"
            diff = IRDiff(added: [newIR.root])
        }

        if !diff.isEmpty {
            onReload?(componentPath, diff)
        }

        return diff
    }

    /// Applies an incremental update using a precomputed diff.
    ///
    /// - Parameter diff: The diff to apply.
    /// - Throws: `HotReloadError` if the update fails.
    public func incrementalUpdate(diff: IRDiff) async throws {
        // The actual UI update is delegated to the renderer via onReload.
        // This method exists so callers can apply a diff directly (e.g. from
        // the Agent workflow) without going through file I/O.
        if !diff.isEmpty {
            onReload?("incremental", diff)
        }
    }

    /// Returns the list of currently watched file paths.
    public var watchedPaths: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(watchers.keys)
    }
}
