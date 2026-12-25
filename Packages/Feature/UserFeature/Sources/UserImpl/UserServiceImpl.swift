import Foundation
import UserInterface

/// 用户服务实现
///
/// 内部实现细节，其他模块不直接依赖此类。
/// 通过 UserServiceProtocol 协议暴露能力。
final class UserServiceImpl: UserServiceProtocol, @unchecked Sendable {
    private var currentUser: UserDTO?
    private let lock = NSLock()
    
    init() {}
    
    func getUser(id: String) async throws -> UserDTO {
        // 模拟网络请求
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1s
        
        // 模拟用户数据
        return UserDTO(
            id: id,
            nickname: "User_\(id)",
            avatarURL: "https://example.com/avatar/\(id).jpg"
        )
    }
    
    func updateUser(_ user: UserDTO) async throws {
        // 模拟网络请求
        try await Task.sleep(nanoseconds: 100_000_000)
        
        lock.lock()
        currentUser = user
        lock.unlock()
    }
    
    func getCurrentUser() async throws -> UserDTO? {
        lock.lock()
        defer { lock.unlock() }
        return currentUser
    }
    
    func logout() async {
        lock.lock()
        currentUser = nil
        lock.unlock()
    }
}
