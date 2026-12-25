import UIKit

/// Debug tool to view and modify environment variables
public final class EnvironmentTool: DebugTool {
    public var name: String { "Environment" }
    public var icon: String { "gear" }

    public func execute() {
        let alert = UIAlertController(
            title: "Environment Info",
            message: environmentInfo(),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))

        topViewController?.present(alert, animated: true)
    }

    private func environmentInfo() -> String {
        var info = [String]()

        info.append("Bundle ID: \(Bundle.main.bundleIdentifier ?? "N/A")")
        info.append("Version: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "N/A")")
        info.append("Build: \(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "N/A")")
        info.append("OS: \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
        info.append("Device: \(UIDevice.current.model)")

        #if DEBUG
        info.append("Debug: YES")
        #else
        info.append("Debug: NO")
        #endif

        return info.joined(separator: "\n")
    }

    private var topViewController: UIViewController? {
        let keyWindow = UIApplication.shared.connectedScenes
            .filter { $0.activationState == .foregroundActive }
            .compactMap { $0 as? UIWindowScene }
            .first?.windows
            .filter { $0.isKeyWindow }
            .first

        var viewController = keyWindow?.rootViewController
        while let presented = viewController?.presentedViewController {
            viewController = presented
        }
        return viewController
    }
}

/// Debug tool to view and clear cache
public final class CacheTool: DebugTool {
    public var name: String { "Cache" }
    public var icon: String { "archivebox" }

    public func execute() {
        let alert = UIAlertController(
            title: "Cache Management",
            message: "Clear app cache?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { _ in
            self.clearCache()
        })

        topViewController?.present(alert, animated: true)
    }

    private func clearCache() {
        URLCache.shared.removeAllCachedResponses()
        // Add additional cache clearing logic as needed
    }

    private var topViewController: UIViewController? {
        let keyWindow = UIApplication.shared.connectedScenes
            .filter { $0.activationState == .foregroundActive }
            .compactMap { $0 as? UIWindowScene }
            .first?.windows
            .filter { $0.isKeyWindow }
            .first

        var viewController = keyWindow?.rootViewController
        while let presented = viewController?.presentedViewController {
            viewController = presented
        }
        return viewController
    }
}

/// Debug tool to view logs
public final class LogsTool: DebugTool {
    public var name: String { "Logs" }
    public var icon: String { "doc.text" }

    public func execute() {
        let alert = UIAlertController(
            title: "Logs",
            message: "View recent logs",
            preferredStyle: .actionSheet
        )
        alert.addAction(UIAlertAction(title: "View Logs", style: .default) { _ in
            // Implement log viewing functionality
        })
        alert.addAction(UIAlertAction(title: "Export Logs", style: .default) { _ in
            // Implement log export functionality
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        topViewController?.present(alert, animated: true)
    }

    private var topViewController: UIViewController? {
        let keyWindow = UIApplication.shared.connectedScenes
            .filter { $0.activationState == .foregroundActive }
            .compactMap { $0 as? UIWindowScene }
            .first?.windows
            .filter { $0.isKeyWindow }
            .first

        var viewController = keyWindow?.rootViewController
        while let presented = viewController?.presentedViewController {
            viewController = presented
        }
        return viewController
    }
}
