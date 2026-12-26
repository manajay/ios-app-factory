import Foundation

/// 用户服务协议
///
/// 其他模块通过此协议与用户模块通信，不依赖具体实现。
/// 遵循依赖反转原则：高层模块依赖抽象，不依赖具体。
///
/// ## 使用示例
///
/// ```swift
/// // 在其他模块中解析并使用
/// if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
///     let user = try await userService.getUser(id: "123")
/// }
/// ```
public protocol UserServiceProtocol: Sendable {
    /// 获取用户信息
    func getUser(id: String) async throws -> UserDTO
    
    /// 更新用户信息
    func updateUser(_ user: UserDTO) async throws
    
    /// 获取当前登录用户
    func getCurrentUser() async throws -> UserDTO?
    
    /// 登出
    func logout() async
}
