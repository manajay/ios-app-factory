import Foundation

/// A crash reporter that installs a native Objective-C exception handler and
/// persists reports to disk. On next launch, previously stored reports are
/// available via `pendingReports()`.
///
/// Signal handlers (SIGSEGV, SIGABRT, etc.) are intentionally not installed
/// because they interfere with debuggers and are unsafe to combine with
/// third-party SDKs. Use Sentry or Crashlytics for full signal coverage.
public final class NativeCrashReporter: CrashReporterProtocol, @unchecked Sendable {
    private let config: CrashReporterConfig
    private let storage: CrashReportStorage
    private var isStarted = false
    private let lock = NSLock()

    // Breadcrumbs kept in an actor for thread safety.
    private let state: State

    public init(config: CrashReporterConfig = CrashReporterConfig()) {
        self.config = config
        self.storage = CrashReportStorage(directory: config.resolvedStorageDirectory())
        self.state = State(maxBreadcrumbs: config.maxBreadcrumbs)
    }

    public func start() async {
        lock.lock()
        defer { lock.unlock() }
        guard !isStarted, config.enabled else { return }
        isStarted = true
        installExceptionHandler()
    }

    public func recordError(_ error: Error, extra: [String: String]) async {
        let breadcrumbs = await state.snapshot()
        let report = CrashReport(
            type: .error,
            message: String(describing: error),
            breadcrumbs: breadcrumbs,
            extra: extra
        )
        storage.write(report)
    }

    public func recordBreadcrumb(_ breadcrumb: CrashBreadcrumb) async {
        await state.append(breadcrumb)
    }

    public func pendingReports() async -> [CrashReport] {
        storage.readAll()
    }

    public func clearReports(ids: [UUID]) async {
        storage.remove(ids: ids)
    }

    // MARK: - Exception Handler

    // Globals for C function pointer access (no closure captures allowed).
    fileprivate static var currentReporter: NativeCrashReporter?
    fileprivate static var previousHandler: NSUncaughtExceptionHandler?

    private func installExceptionHandler() {
        NativeCrashReporter.previousHandler = NSGetUncaughtExceptionHandler()
        NativeCrashReporter.currentReporter = self
        NSSetUncaughtExceptionHandler(nativeExceptionHandler)
    }

    // MARK: - State

    private actor State {
        private let maxBreadcrumbs: Int
        private var breadcrumbs: [CrashBreadcrumb] = []

        init(maxBreadcrumbs: Int) {
            self.maxBreadcrumbs = maxBreadcrumbs
        }

        func append(_ breadcrumb: CrashBreadcrumb) {
            breadcrumbs.append(breadcrumb)
            if breadcrumbs.count > maxBreadcrumbs {
                breadcrumbs.removeFirst(breadcrumbs.count - maxBreadcrumbs)
            }
        }

        func snapshot() -> [CrashBreadcrumb] {
            breadcrumbs
        }
    }
}

// MARK: - C-level Exception Handler

/// Non-capturing top-level function usable as a C function pointer.
private func nativeExceptionHandler(_ exception: NSException) {
    NativeCrashReporter.currentReporter?.handleException(exception)
    NativeCrashReporter.previousHandler?(exception)
}

// Expose handleException to the free function (it's private on the class).
extension NativeCrashReporter {
    fileprivate func handleException(_ exception: NSException) {
        let report = CrashReport(
            type: .exception,
            message: "\(exception.name.rawValue): \(exception.reason ?? "")",
            stackTrace: exception.callStackSymbols.joined(separator: "\n"),
            breadcrumbs: [],
            extra: ["thread": Thread.isMainThread ? "main" : "background"]
        )
        storage.write(report)
    }
}

// MARK: - Crash Report Storage

/// Persists crash reports as JSON files in a directory. Designed to be called
/// from the exception handler path, so it uses synchronous Foundation I/O.
final class CrashReportStorage: @unchecked Sendable {
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let lock = NSLock()

    init(directory: URL) {
        self.directory = directory
    }

    func write(_ report: CrashReport) {
        lock.lock()
        defer { lock.unlock() }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("\(report.id.uuidString).json")
            let data = try encoder.encode(report)
            try data.write(to: url, options: .atomic)
        } catch {
            // Crash handler must not propagate errors — swallow silently.
        }
    }

    func readAll() -> [CrashReport] {
        lock.lock()
        defer { lock.unlock() }
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return [] }
        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url in
            guard url.pathExtension == "json" else { return nil }
            let data = try? Data(contentsOf: url)
            return data.flatMap { try? decoder.decode(CrashReport.self, from: $0) }
        }
    }

    func remove(ids: [UUID]) {
        lock.lock()
        defer { lock.unlock() }
        let fm = FileManager.default
        for id in ids {
            let url = directory.appendingPathComponent("\(id.uuidString).json")
            try? fm.removeItem(at: url)
        }
    }
}
