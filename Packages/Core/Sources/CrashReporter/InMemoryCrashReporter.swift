import Foundation

/// In-memory crash reporter for testing and development. Stores reports in
/// memory and does not persist across launches. Not safe for production use
/// because reports are lost when the process exits.
public actor InMemoryCrashReporter: CrashReporterProtocol {
    private let config: CrashReporterConfig
    private(set) public var reports: [CrashReport] = []
    private(set) public var breadcrumbs: [CrashBreadcrumb] = []
    private(set) public var isStarted = false

    public init(config: CrashReporterConfig = CrashReporterConfig()) {
        self.config = config
    }

    public func start() async {
        guard !isStarted else { return }
        isStarted = true
    }

    public func recordError(_ error: Error, extra: [String: String]) async {
        guard isStarted else { return }
        let report = CrashReport(
            type: .error,
            message: String(describing: error),
            breadcrumbs: breadcrumbs,
            extra: extra
        )
        reports.append(report)
    }

    public func recordBreadcrumb(_ breadcrumb: CrashBreadcrumb) async {
        breadcrumbs.append(breadcrumb)
        if breadcrumbs.count > config.maxBreadcrumbs {
            breadcrumbs.removeFirst(breadcrumbs.count - config.maxBreadcrumbs)
        }
    }

    public func pendingReports() async -> [CrashReport] {
        reports
    }

    public func clearReports(ids: [UUID]) async {
        let idSet = Set(ids)
        reports.removeAll { idSet.contains($0.id) }
    }

    public func reset() {
        reports.removeAll()
        breadcrumbs.removeAll()
        isStarted = false
    }
}
