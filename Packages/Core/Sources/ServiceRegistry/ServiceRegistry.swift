import Foundation

/// ServiceRegistry - 服务注册表
///
/// Protocol-Service 跨模块通信模式的核心组件。
/// 负责服务的注册、解析和生命周期管理。
///
/// ## 设计原则
///
/// 1. **内部强类型**：90% 的模块间通信通过 Protocol-Service 完成
/// 2. **编译期安全**：服务协议在编译期检查，避免运行时错误
/// 3. **生命周期管理**：支持 singleton、userScoped、transient 三种策略
///
/// ## 使用示例
///
/// ```swift
/// // 定义服务协议
/// protocol UserServiceProtocol: ServiceProtocol {
///     func getUser(id: String) async throws -> UserDTO
/// }
///
/// // 注册服务
/// ServiceRegistry.shared.register(UserServiceProtocol.self, lifecycle: .userScoped) {
///     UserServiceImpl()
/// }
///
/// // 解析服务
/// if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
///     let user = try await userService.getUser(id: "123")
/// }
///
/// // 用户登出时清空 userScoped 服务
/// ServiceRegistry.shared.clearUserScoped()
/// ```
///
/// ## 线程安全
///
/// ServiceRegistry 使用锁保证线程安全。
public final class ServiceRegistry: @unchecked Sendable {
    
    /// 全局共享实例
    public static let shared = ServiceRegistry()
    
    /// 锁保证线程安全
    private let lock = NSRecursiveLock()
    
    /// 服务工厂
    private var factories: [ObjectIdentifier: () -> Any] = [:]
    
    /// 单例缓存
    private var singletons: [ObjectIdentifier: Any] = [:]
    
    /// 用户级服务缓存
    private var userScopedServices: [ObjectIdentifier: Any] = [:]
    
    /// 服务生命周期记录
    private var lifecycles: [ObjectIdentifier: ServiceLifecycle] = [:]
    
    /// 私有初始化，使用 shared 访问
    private init() {}
    
    // MARK: - 注册
    
    /// 注册服务
    ///
    /// - Parameters:
    ///   - type: 服务协议类型
    ///   - lifecycle: 服务生命周期，默认 .singleton
    ///   - factory: 服务工厂闭包
    ///
    /// ## 示例
    ///
    /// ```swift
    /// ServiceRegistry.shared.register(UserServiceProtocol.self, lifecycle: .userScoped) {
    ///     UserServiceImpl()
    /// }
    /// ```
    public func register<T>(
        _ type: T.Type,
        lifecycle: ServiceLifecycle = .singleton,
        factory: @escaping () -> T
    ) {
        let key = ObjectIdentifier(type)
        lock.lock()
        defer { lock.unlock() }
        
        factories[key] = factory
        lifecycles[key] = lifecycle
        
        // 如果是 singleton 或 userScoped，立即创建实例
        if lifecycle == .singleton {
            singletons[key] = factory()
        } else if lifecycle == .userScoped {
            userScopedServices[key] = factory()
        }
    }
    
    /// 注册已存在的服务实例
    ///
    /// - Parameters:
    ///   - type: 服务协议类型
    ///   - instance: 服务实例
    ///   - lifecycle: 服务生命周期
    public func register<T>(
        _ type: T.Type,
        instance: T,
        lifecycle: ServiceLifecycle = .singleton
    ) {
        let key = ObjectIdentifier(type)
        lock.lock()
        defer { lock.unlock() }
        
        lifecycles[key] = lifecycle
        
        switch lifecycle {
        case .singleton:
            singletons[key] = instance
        case .userScoped:
            userScopedServices[key] = instance
        case .transient:
            // transient 不缓存，但需要存储工厂
            factories[key] = { instance }
        }
    }
    
    // MARK: - 解析
    
    /// 解析服务
    ///
    /// - Parameter type: 服务协议类型
    /// - Returns: 服务实例，如果未注册则返回 nil
    ///
    /// ## 示例
    ///
    /// ```swift
    /// guard let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) else {
    ///     print("UserService not registered")
    ///     return
    /// }
    /// ```
    public func resolve<T>(_ type: T.Type) -> T? {
        let key = ObjectIdentifier(type)
        lock.lock()
        defer { lock.unlock() }
        
        guard let lifecycle = lifecycles[key] else {
            // 服务未注册
            return nil
        }
        
        switch lifecycle {
        case .singleton:
            return singletons[key] as? T
            
        case .userScoped:
            return userScopedServices[key] as? T
            
        case .transient:
            // 每次创建新实例
            guard let factory = factories[key] else { return nil }
            return factory() as? T
        }
    }
    
    /// 解析服务，如果未注册则抛出错误
    ///
    /// - Parameter type: 服务协议类型
    /// - Returns: 服务实例
    /// - Throws: ServiceRegistryError.notRegistered
    public func resolveOrThrow<T>(_ type: T.Type) throws -> T {
        guard let service = resolve(type) else {
            throw ServiceRegistryError.notRegistered(String(describing: type))
        }
        return service
    }
    
    // MARK: - 生命周期管理
    
    /// 清空所有 userScoped 服务
    ///
    /// **重要**：用户登出时必须调用此方法，防止串号。
    ///
    /// ## 示例
    ///
    /// ```swift
    /// func logout() {
    ///     // 清空用户级服务
    ///     ServiceRegistry.shared.clearUserScoped()
    ///     // 其他登出逻辑...
    /// }
    /// ```
    public func clearUserScoped() {
        lock.lock()
        defer { lock.unlock() }
        
        userScopedServices.removeAll()
    }
    
    /// 清空所有服务（用于测试）
    public func resetAll() {
        lock.lock()
        defer { lock.unlock() }
        
        factories.removeAll()
        singletons.removeAll()
        userScopedServices.removeAll()
        lifecycles.removeAll()
    }
    
    // MARK: - 检查
    
    /// 检查服务是否已注册
    ///
    /// - Parameter type: 服务协议类型
    /// - Returns: 是否已注册
    public func isRegistered<T>(_ type: T.Type) -> Bool {
        let key = ObjectIdentifier(type)
        lock.lock()
        defer { lock.unlock() }
        
        return lifecycles[key] != nil
    }
    
    /// 获取所有已注册的服务类型数量
    public var registeredServiceCount: Int {
        lock.lock()
        defer { lock.unlock() }
        
        return lifecycles.count
    }
}

// MARK: - Errors

/// ServiceRegistry 错误类型
public enum ServiceRegistryError: Error, CustomStringConvertible {
    /// 服务未注册
    case notRegistered(String)
    
    /// 循环依赖
    case circularDependency(String)
    
    public var description: String {
        switch self {
        case .notRegistered(let type):
            return "Service '\(type)' is not registered in ServiceRegistry"
        case .circularDependency(let chain):
            return "Circular dependency detected: \(chain)"
        }
    }
}
