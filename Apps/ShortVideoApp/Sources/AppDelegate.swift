#if canImport(UIKit)
import UIKit
import DI
import WebSocketKit
import AgentDebugKit

/// ShortVideoApp entry point — demonstrates WebSocket connection + media service wiring.
///
/// Shows how a short video app boots:
/// 1. Register media services (VideoPreloader, VideoRecorder, BeautyFilter)
/// 2. Connect WebSocket for real-time notifications
/// 3. Setup root TabBar (Feed / Record / Profile)
@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    private let context = AppContext.shared

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // --- Agent Debug Kit (DEBUG only) ---
        #if DEBUG
        AgentDebugKit.shared.start()
        logInfo("ShortVideoApp", "AgentDebugKit started on port 50067")
        #endif

        registerServices()

        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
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
}
#endif
