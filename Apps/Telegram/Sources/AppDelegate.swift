#if canImport(UIKit)
import UIKit
import DI
import Networking
import ReactiveKit
import MessageBus
import Keychain
import DesignSystem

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

    var window: UIWindow?
    private let appContext = AppContext.shared

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // 1. Register services in the service locator.
        registerServices()

        // 2. Configure default theme.
        ThemeManager.shared.apply(theme: .light)

        // 3. Publish app-launched event on the message bus.
        MessageBus.shared.publish(AppEvent.launched)

        // 4. Root UI — tab bar with Chats / Contacts / Settings.
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = makeRootTabBar()
        window?.makeKeyAndVisible()

        // 5. Kick off background sync.
        try? appContext.service(SyncService.self).start()

        return true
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

    // MARK: - Root UI

    private func makeRootTabBar() -> UITabBarController {
        let chats = UINavigationController(rootViewController: ChatListViewController())
        chats.tabBarItem = UITabBarItem(title: "Chats", image: UIImage(systemName: "bubble.left.and.bubble.right"), tag: 0)

        let contacts = UINavigationController(rootViewController: ContactsViewController())
        contacts.tabBarItem = UITabBarItem(title: "Contacts", image: UIImage(systemName: "person.2"), tag: 1)

        let settings = UINavigationController(rootViewController: SettingsViewController())
        settings.tabBarItem = UITabBarItem(title: "Settings", image: UIImage(systemName: "gear"), tag: 2)

        let tabBar = UITabBarController()
        tabBar.viewControllers = [chats, contacts, settings]
        return tabBar
    }
}
#endif
