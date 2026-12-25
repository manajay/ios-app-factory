#if canImport(UIKit)
import UIKit

/// ShortVideoApp scene delegate — manages the app's UIWindow lifecycle.
///
/// Required for iOS 27+ which mandates UIScene-based app lifecycle.
class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = makeRootTabBar()
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
    }

    // MARK: - Root UI

    private func makeRootTabBar() -> UITabBarController {
        let feed = UINavigationController(rootViewController: FeedViewController())
        feed.tabBarItem = UITabBarItem(title: "Feed", image: UIImage(systemName: "play.rectangle.fill"), tag: 0)

        let record = UINavigationController(rootViewController: RecordViewController())
        record.tabBarItem = UITabBarItem(title: "Record", image: UIImage(systemName: "plus.circle.fill"), tag: 1)

        let profile = UINavigationController(rootViewController: ProfileViewController())
        profile.tabBarItem = UITabBarItem(title: "Profile", image: UIImage(systemName: "person.circle.fill"), tag: 2)

        let tabBar = UITabBarController()
        tabBar.viewControllers = [feed, record, profile]
        return tabBar
    }
}
#endif
