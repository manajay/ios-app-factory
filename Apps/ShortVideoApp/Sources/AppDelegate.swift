#if canImport(UIKit)
import UIKit
import DI
import WebSocketKit

/// ShortVideoApp entry point — demonstrates WebSocket connection + media service wiring.
///
/// Shows how a short video app boots:
/// 1. Register media services (VideoPreloader, VideoRecorder, BeautyFilter)
/// 2. Connect WebSocket for real-time notifications
/// 3. Setup root TabBar (Feed / Record / Profile)
@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?
    private let context = AppContext.shared

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        registerServices()
        setupRootUI()

        return true
    }

    // MARK: - Services

    private func registerServices() {
        // Video service — manages preloading + chunked downloads
        let videoService = VideoService()
        context.registerSingleton(VideoService.self, instance: videoService)

        // WebSocket — real-time notifications (likes, comments, follows)
        let socketService = SocketService()
        context.registerSingleton(SocketService.self, instance: socketService)
        socketService.connect()

        // Share service — social platform integration
        let shareService = ShareService()
        context.registerSingleton(ShareService.self, instance: shareService)
    }

    // MARK: - Root UI

    private func setupRootUI() {
        window = UIWindow(frame: UIScreen.main.bounds)

        let tabBar = UITabBarController()
        tabBar.viewControllers = [
            UINavigationController(rootViewController: FeedViewController()),
            UINavigationController(rootViewController: RecordViewController()),
            UINavigationController(rootViewController: ProfileViewController()),
        ]

        tabBar.tabBar.items?[0].title = "Feed"
        tabBar.tabBar.items?[1].title = "Record"
        tabBar.tabBar.items?[2].title = "Profile"

        window?.rootViewController = tabBar
        window?.makeKeyAndVisible()
    }
}
#endif
