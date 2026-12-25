import Foundation

/// Per-account isolated service context.
///
/// Each account gets its own AccountContext with independent DI Container and Environment.
/// This ensures data isolation between accounts — messages, settings, and services
/// for account A are completely separate from account B.
///
/// Usage:
/// ```swift
/// let context = AccountContext(account: account)
/// context.container.register(ChatService.self) { _ in ChatService() }
/// context.environment.set(UserID.self, account.id)
///
/// let chat = try context.container.resolve(ChatService.self)
/// ```
public final class AccountContext: @unchecked Sendable {

    /// The account this context belongs to.
    public let account: Account

    /// Isolated DI container for this account.
    public let container: Container

    /// Isolated environment for this account.
    public let environment: Environment

    /// Creation time.
    public let createdAt: Date

    private let lock = NSLock()
    private var _isActive: Bool

    /// Whether this context is currently active (selected by the user).
    public var isActive: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _isActive }
        set { lock.lock(); _isActive = newValue; lock.unlock() }
    }

    public init(account: Account, container: Container = Container()) {
        self.account = account
        self.container = container
        self.environment = Environment()
        self.createdAt = Date()
        self._isActive = false

        // Pre-populate environment with account info
        environment.set(Account.self, account)
    }

    /// Resolve a required service from this account's container.
    public func service<T>(_ type: T.Type) throws -> T {
        try container.resolve(type)
    }

    /// Resolve an optional service from this account's container.
    public func optionalService<T>(_ type: T.Type) -> T? {
        container.resolveOptional(type)
    }

    /// Register a service in this account's container.
    @discardableResult
    public func register<T>(
        _ type: T.Type,
        lifetime: ServiceLifetime = .single,
        factory: @escaping (Container) -> T
    ) -> Self {
        container.register(type, lifetime: lifetime, factory: factory)
        return self
    }

    /// Tear down this context — clears all registered services.
    public func tearDown() {
        container.removeAll()
        isActive = false
    }
}
