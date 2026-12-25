import Foundation
import DI

/// Crash reporting plugin.
///
/// Provides crash reporting capabilities. In production, this would
/// integrate with Crashlytics, Bugsnag, or a custom crash reporter.
final class CrashReporterPlugin: Plugin {
    static let identifier = "crash-reporter"
    static let version = "1.0.0"
    static let priority = 200 // Highest priority - load first
    static let dependencies: [String] = [] // No deps - should load first

    private var breadcrumbs: [String] = []
    private let maxBreadcrumbs = 100

    func onLoad(context: PluginContext) {
        print("[CrashReporterPlugin] Loaded")
        // In production: initialize crash reporting SDK
        // Crashlytics.crashlytics().record(customizedOptions: ...)
    }

    func onUnload() {
        print("[CrashReporterPlugin] Unloaded")
    }

    func onMessage(_ message: PluginMessage) -> PluginMessage? {
        switch message.type {
        case "breadcrumb":
            if let text: String = message.value(forKey: "text") {
                addBreadcrumb(text)
            }
            return nil

        case "setUser":
            if let userId: String = message.value(forKey: "userId") {
                setUser(userId: userId)
            }
            return nil

        default:
            return nil
        }
    }

    /// Add a breadcrumb for crash context
    func addBreadcrumb(_ text: String) {
        breadcrumbs.append(text)
        if breadcrumbs.count > maxBreadcrumbs {
            breadcrumbs.removeFirst()
        }
    }

    /// Set user info for crash reports
    func setUser(userId: String, email: String? = nil) {
        // In production: Crashlytics.crashlytics().setUserID(userId)
        addBreadcrumb("User: \(userId)")
    }

    /// Record a non-fatal error
    func recordError(_ error: Error, userInfo: [String: Any] = [:]) {
        // In production: Crashlytics.crashlytics().record(error: error)
        addBreadcrumb("Error: \(error.localizedDescription)")
    }
}
