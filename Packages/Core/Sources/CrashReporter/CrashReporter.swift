import Foundation

// MARK: - Breadcrumb

/// A contextual event recorded before a crash, useful for post-mortem debugging.
public struct CrashBreadcrumb: Codable, Equatable, Sendable {
    public let timestamp: Date
    public let message: String
    public let category: String
    public let level: CrashBreadcrumbLevel

    public init(
        timestamp: Date = Date(),
        message: String,
        category: String = "default",
        level: CrashBreadcrumbLevel = .info
    ) {
        self.timestamp = timestamp
        self.message = message
        self.category = category
        self.level = level
    }
}

public enum CrashBreadcrumbLevel: String, Codable, Sendable {
    case debug
    case info
    case warning
    case error
    case critical
}

// MARK: - Crash Report

/// A recorded crash or non-fatal error event.
public struct CrashReport: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let type: CrashReportType
    public let message: String
    public let stackTrace: String?
    public let breadcrumbs: [CrashBreadcrumb]
    public let extra: [String: String]

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        type: CrashReportType,
        message: String,
        stackTrace: String? = nil,
        breadcrumbs: [CrashBreadcrumb] = [],
        extra: [String: String] = [:]
    ) {
        self.id = id
        self.timestamp = timestamp
        self.type = type
        self.message = message
        self.stackTrace = stackTrace
        self.breadcrumbs = breadcrumbs
        self.extra = extra
    }
}

public enum CrashReportType: String, Codable, Sendable {
    case exception   // Uncaught ObjC/Swift exception
    case signal      // POSIX signal (SIGABRT, SIGSEGV, etc.)
    case error       // Non-fatal recorded error
}

// MARK: - CrashReporter Protocol

/// Records crashes and non-fatal errors. Implementations may forward to
/// Sentry, Firebase Crashlytics, or store locally.
public protocol CrashReporterProtocol {
    /// Start monitoring for crashes.
    func start() async

    /// Record a non-fatal error for later analysis.
    func recordError(_ error: Error, extra: [String: String]) async

    /// Append a breadcrumb that will be included in the next crash report.
    func recordBreadcrumb(_ breadcrumb: CrashBreadcrumb) async

    /// Pending reports that have not yet been uploaded.
    func pendingReports() async -> [CrashReport]

    /// Mark reports as uploaded and remove them from local storage.
    func clearReports(ids: [UUID]) async
}

public extension CrashReporterProtocol {
    func recordError(_ error: Error, extra: [String: String] = [:]) async {
        await recordError(error, extra: extra)
    }

    func recordBreadcrumb(message: String, category: String = "default", level: CrashBreadcrumbLevel = .info) async {
        await recordBreadcrumb(CrashBreadcrumb(message: message, category: category, level: level))
    }
}
