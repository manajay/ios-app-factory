import Foundation

/// ModuleAssembly - 模块装配协议
///
/// 定义模块的服务注册方式，是显式注册机制的核心。
/// 每个业务模块实现此协议，在应用启动时统一装配。
///
/// ## 设计原则
///
/// 1. **显式注册**：零运行时开销，构建期可检查
/// 2. **依赖声明**：模块间依赖关系清晰可见
/// 3. **拓扑排序**：自动处理模块依赖顺序
///
/// ## 使用示例
///
/// ```swift
/// // 定义用户模块
/// enum UserModule: ModuleAssembly {
///     static var name: String { "UserModule" }
///     
///     static var dependencies: [ModuleAssembly.Type] {
///         [NetworkModule.self, StorageModule.self]
///     }
///     
///     static func assemble(services: ServiceRegistry) {
///         services.register(UserServiceProtocol.self, lifecycle: .userScoped) {
///             UserServiceImpl()
///         }
///         services.register(UserRepositoryProtocol.self, lifecycle: .userScoped) {
///             UserRepositoryImpl()
///         }
///     }
/// }
///
/// // 应用启动时装配
/// AppAssembly.bootstrap(modules: [
///     NetworkModule.self,
///     StorageModule.self,
///     UserModule.self,
///     OrderModule.self
/// ])
/// ```
///
/// ## 注意事项
///
/// - 模块装配顺序由依赖关系自动决定
/// - 循环依赖会导致启动崩溃（开发期即可发现）
/// - 每个模块应该只在自己的 Assembly 中注册服务
public protocol ModuleAssembly {
    /// 模块名称，用于日志和调试
    static var name: String { get }
    
    /// 模块依赖的其他模块
    /// 默认返回空数组
    static var dependencies: [ModuleAssembly.Type] { get }
    
    /// 装配服务到 ServiceRegistry
    /// - Parameter services: 服务注册表
    static func assemble(services: ServiceRegistry)
}

// MARK: - Default Implementation

public extension ModuleAssembly {
    static var dependencies: [ModuleAssembly.Type] { [] }
}
