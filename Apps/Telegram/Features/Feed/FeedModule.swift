import Foundation
import DI

/// Feed feature module - demonstrates SwipeKit integration.
///
/// This module shows how to use SwipePageController for a TikTok/Reels-style
/// vertical feed of video/image content.
final class FeedModule: FeatureModule {
    static let identifier = "feed"
    static let dependencies: [String] = []

    private let container: Container

    init(container: Container = .shared) {
        self.container = container
    }

    func registerServices(in container: Container) {
        container.register(FeedService.self, lifetime: .single) { _ in
            FeedServiceImpl()
        }
    }

    func registerRoutes(in registry: RouteRegistering) {
        registry.registerRoute(pattern: "/feed") { _ in
            FeedViewController(
                viewModel: FeedViewModel(
                    service: try! AppContext.shared.service(FeedService.self)
                )
            )
        }
    }

    func onActivate() {
        print("[FeedModule] Activated")
    }
}
