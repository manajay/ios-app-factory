#if canImport(UIKit)
import UIKit
import DI
import Networking
import ReactiveKit
import MessageBus
import Keychain
import DesignSystem
import AgentDebugKit

/// Telegram-style messaging app entry point.
///
/// Demonstrates the App Factory's communication/social capabilities:
/// - Service locator via AppContext (A3 / DI)
/// - Environment<T> for passing account context (A3)
/// - Theme switching (A4 / DesignSystem)
/// - SSLPinningDelegate for secure transport (F1 / Networking)
/// - WebSocketClient for real-time messaging (G1 / WebSocketKit)
/// - ReactiveKit data binding (A1)
/// - MessageBus for cross-module communication (Core)
@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    private let appContext = AppContext.shared

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // --- Agent Debug Kit (DEBUG only) ---
        #if DEBUG
        AgentDebugKit.shared.start()
        logInfo("Telegram", "AgentDebugKit started on port 50067")
        #endif

        // 1. Register services in the service locator.
        registerServices()

        // 2. Configure default theme.
        ThemeManager.shared.setPreference(.light)

        // 3. Publish app-launched event on the message bus.
        Task { await MessageBus.shared.publish(AppEvent.launched) }

        // 4. Kick off background sync.
        try? appContext.service(SyncService.self).start()

        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    // MARK: - Service Registration

    private func registerServices() {
        // Environment — current user account injected once, read everywhere.
        let environment = AppEnvironment(currentUser: .demo)
        appContext.registerSingleton(AppEnvironment.self, instance: environment)

        // NetworkService — HTTP + WebSocket, SSL pinned.
        let network = NetworkService()
        appContext.registerSingleton(NetworkService.self, instance: network)

        // SyncService — message synchronization.
        let sync = SyncService(network: network)
        appContext.registerSingleton(SyncService.self, instance: sync)

        // ChatViewModel — shared across the chat list + detail.
        let chatVM = ChatViewModel(network: network, sync: sync)
        appContext.registerSingleton(ChatViewModel.self, instance: chatVM)
    }
}
#endif
