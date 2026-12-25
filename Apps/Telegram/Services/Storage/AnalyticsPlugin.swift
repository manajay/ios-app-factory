import Foundation
import DI

/// Analytics plugin - demonstrates the Plugin protocol.
///
/// This plugin provides app analytics tracking capabilities.
final class AnalyticsPlugin: Plugin {
    static let identifier = "analytics"
    static let version = "1.0.0"
    static let priority = 100 // High priority - load early
    static let dependencies: [String] = []

    private var isEnabled = false
    private var eventLog: [(event: String, properties: [String: Any], timestamp: Date)] = []

    func onLoad(context: PluginContext) {
        isEnabled = context.value(forKey: "enabled") ?? true
        print("[AnalyticsPlugin] Loaded (enabled: \(isEnabled))")
    }

    func onUnload() {
        print("[AnalyticsPlugin] Unloaded (\(eventLog.count) events logged)")
    }

    func onMessage(_ message: PluginMessage) -> PluginMessage? {
        switch message.type {
        case "track":
            if let event: String = message.value(forKey: "event") {
                let properties = message.payload["properties"] as? [String: Any] ?? [:]
                track(event: event, properties: properties)
            }
            return nil

        case "getStats":
            return PluginMessage(
                type: "stats",
                sender: Self.identifier,
                payload: ["eventCount": eventLog.count],
                target: message.sender
            )

        default:
            return nil
        }
    }

    /// Track an analytics event
    func track(event: String, properties: [String: Any] = [:]) {
        guard isEnabled else { return }
        eventLog.append((event: event, properties: properties, timestamp: Date()))
        // In production: send to analytics backend
    }

    /// Get event count
    var eventCount: Int { eventLog.count }
}
