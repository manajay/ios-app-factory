import Foundation
import DI
import MessageBus

/// Account information propagated through the app via Environment<T>.
///
/// Demonstrates the A3 pattern — a single typed container registered in the
/// service locator and read by any feature that needs the current user.
struct AppEnvironment {
    let currentUser: User

    struct User {
        let id: String
        let displayName: String
        let avatarURL: URL?

        static let demo = User(
            id: "user-001",
            displayName: "Demo User",
            avatarURL: nil
        )
    }
}

/// Convenience accessor for the service locator.
///
/// Each app in the factory defines its own AppContext to keep the
/// composition root explicit and the feature modules decoupled.
final class AppContext {
    static let shared = AppContext()
    private init() {}

    /// Typed service lookup.
    func service<T>(_ type: T.Type) throws -> T {
        return try Container.shared.resolve(type)
    }

    /// Register a singleton instance.
    func registerSingleton<T>(_ type: T.Type, instance: T) {
        Container.shared.register(type, factory: { _ in instance })
    }
}

/// Cross-module events published on the MessageBus.
///
/// Any module can publish; any module can subscribe. The bus keeps
/// features decoupled — the Settings screen toggles the theme, the
/// Chat list re-renders.
enum AppEvent {
    case launched
    case themeChanged
    case didReceiveMessage(conversationId: String)
    case didLogout
}

extension AppEvent: Message {}
