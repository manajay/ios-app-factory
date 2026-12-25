import Foundation
import DI

/// Chat feature module for the Telegram reference app.
///
/// This module demonstrates the Controller → Page → Component pattern.
/// It registers its services and routes with the app context.
final class ChatModule: FeatureModule {
    static let identifier = "chat"
    static let dependencies: [String] = []

    private let container: Container
    private let routeRegistry: RouteRegistering?

    init(container: Container = .shared, routeRegistry: RouteRegistering? = nil) {
        self.container = container
        self.routeRegistry = routeRegistry
    }

    func registerServices(in container: Container) {
        // Register Chat service
        container.register(ChatService.self, lifetime: .single) { container in
            ChatServiceImpl()
        }

        // Register Chat repository
        container.register(ChatRepository.self, lifetime: .single) { container in
            ChatRepositoryImpl()
        }
    }

    func registerRoutes(in registry: RouteRegistering) {
        registry.registerRoute(pattern: "/chat") { [weak self] _ in
            ChatListViewController(page: ChatListPage(viewModel: ChatListViewModel(
                service: try! AppContext.shared.service(ChatService.self)
            )))
        }
        registry.registerRoute(pattern: "/chat/:id") { [weak self] params in
            let chatId = params["id"] ?? ""
            return ChatDetailViewController(page: ChatDetailPage(
                chatId: chatId,
                viewModel: ChatDetailViewModel(
                    chatId: chatId,
                    service: try! AppContext.shared.service(ChatService.self)
                )
            ))
        }
    }

    func onActivate() {
        print("[ChatModule] Activated")
    }

    func onDeactivate() {
        print("[ChatModule] Deactivated")
    }
}
