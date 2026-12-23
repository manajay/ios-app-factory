import Foundation

/// Configuration for the crash reporter.
public struct CrashReporterConfig: Sendable {
    /// Whether crash monitoring is enabled.
    public let enabled: Bool

    /// Maximum breadcrumbs kept in memory (FIFO). Default: 50.
    public let maxBreadcrumbs: Int

    /// Directory for persisting crash reports. Defaults to `Caches/crash-reports/`.
    public let storageDirectory: URL?

    /// Sampling rate for crash uploads (0.0...1.0). Default: 1.0 (always).
    public let sampleRate: Double

    public init(
        enabled: Bool = true,
        maxBreadcrumbs: Int = 50,
        storageDirectory: URL? = nil,
        sampleRate: Double = 1.0
    ) {
        self.enabled = enabled
        self.maxBreadcrumbs = max(1, maxBreadcrumbs)
        self.storageDirectory = storageDirectory
        self.sampleRate = min(1.0, max(0.0, sampleRate))
    }

    /// Default storage path: `<Caches>/crash-reports/`.
    public func resolvedStorageDirectory() -> URL {
        if let dir = storageDirectory { return dir }
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches.appendingPathComponent("crash-reports", isDirectory: true)
    }
}
