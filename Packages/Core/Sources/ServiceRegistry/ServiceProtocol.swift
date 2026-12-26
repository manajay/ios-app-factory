/// ServiceProtocol - 服务协议标记
///
/// 所有通过 ServiceRegistry 注册和解析的服务都必须遵循此协议。
/// 这是 Protocol-Service 跨模块通信模式的基础。
///
/// ## 使用示例
///
/// ```swift
/// // 1. 在 Interface 层定义服务协议
/// public protocol UserServiceProtocol: ServiceProtocol {
///     func getUser(id: String) async throws -> UserDTO
///     func updateUser(_ user: UserDTO) async throws
/// }
///
/// // 2. 在 Impl 层实现服务
/// final class UserServiceImpl: UserServiceProtocol {
///     func getUser(id: String) async throws -> UserDTO { ... }
///     func updateUser(_ user: UserDTO) async throws { ... }
/// }
///
/// // 3. 在 ModuleAssembly 中注册
/// services.register(UserServiceProtocol.self, lifecycle: .userScoped) {
///     UserServiceImpl()
/// }
///
/// // 4. 在其他模块中解析使用
/// if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
///     let user = try await userService.getUser(id: "123")
/// }
/// ```
///
/// ## 设计原则
///
/// - 服务协议应遵循**接口隔离原则**：只暴露必要的方法
/// - 使用最小 DTO 投影，避免传递完整 Entity
/// - 服务协议应放在独立的 Interface Target 中
///
/// - Important: 服务协议不应包含任何 UI 类型（如 UIView、UIViewController）
public protocol ServiceProtocol: AnyObject {}
