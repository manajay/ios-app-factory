import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        window = UIWindow(frame: UIScreen.main.bounds)

        let feedVC = FeedViewController()
        let navController = UINavigationController(rootViewController: feedVC)
        window?.rootViewController = navController
        window?.makeKeyAndVisible()

        return true
    }
}
