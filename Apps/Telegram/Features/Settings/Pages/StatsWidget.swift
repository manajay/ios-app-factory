import Foundation
import DI

/// A demo widget for the Telegram reference app.
///
/// This widget provides a home screen widget showing latest message counts.
/// Demonstrates the Widget protocol and WidgetRegistry integration.
final class StatsWidget: Widget {
    static let identifier = "stats"
    static let version = "1.0.0"

    private var refreshTimer: Timer?

    var capabilities: [WidgetCapability] {
        return [
            .homeScreen,
            .backgroundTask(identifier: "stats.refresh"),
            .component(name: "StatsSummary")
        ]
    }

    func onLoad(context: WidgetContext) {
        print("[StatsWidget] Loaded")
        // Start periodic refresh if configured
        if let interval: TimeInterval = context.value(forKey: "refreshInterval") {
            startPeriodicRefresh(interval: interval)
        }
    }

    func onUnload() {
        print("[StatsWidget] Unloaded")
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func onEvent(_ event: WidgetEvent) {
        switch event {
        case .appForeground:
            print("[StatsWidget] App foregrounded - refreshing")
            refresh()
        case .appBackground:
            print("[StatsWidget] App backgrounded")
        case .refresh:
            refresh()
        case .userInteraction(let params):
            print("[StatsWidget] User interaction: \(params)")
        case .custom(let name, let data):
            print("[StatsWidget] Custom event: \(name)")
        }
    }

    private func refresh() {
        // In production: fetch latest stats and update WidgetKit timeline
        print("[StatsWidget] Refreshing stats...")
    }

    private func startPeriodicRefresh(interval: TimeInterval) {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }
}
