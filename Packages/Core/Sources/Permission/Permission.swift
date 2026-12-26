import Foundation

/// 权限级别
public enum PermissionLevel: String, Codable {
    /// 默认允许
    case allow
    /// 需要确认
    case ask
    /// 禁止访问
    case never
}

/// Agent 权限配置
public struct AgentPermissions: Codable {
    /// 读取代码
    public var readCode: PermissionLevel = .allow
    
    /// 修改代码
    public var writeCode: PermissionLevel = .ask
    
    /// 运行测试
    public var runTests: PermissionLevel = .allow
    
    /// 构建项目
    public var build: PermissionLevel = .allow
    
    /// 部署
    public var deploy: PermissionLevel = .never
    
    /// 访问网络
    public var network: PermissionLevel = .ask
    
    /// 访问文件系统
    public var fileSystem: PermissionLevel = .ask
    
    public init() {}
}

/// 权限管理器
public class PermissionManager {
    public static let shared = PermissionManager()
    
    private var permissions: AgentPermissions
    private let lock = NSRecursiveLock()
    
    private init() {
        self.permissions = AgentPermissions()
    }
    
    /// 检查权限
    public func checkPermission(_ action: String) -> PermissionLevel {
        lock.lock()
        defer { lock.unlock() }
        
        switch action {
        case "read_code":
            return permissions.readCode
        case "write_code":
            return permissions.writeCode
        case "run_tests":
            return permissions.runTests
        case "build":
            return permissions.build
        case "deploy":
            return permissions.deploy
        case "network":
            return permissions.network
        case "file_system":
            return permissions.fileSystem
        default:
            return .never
        }
    }
    
    /// 请求权限
    public func requestPermission(_ action: String, completion: @escaping (Bool) -> Void) {
        let level = checkPermission(action)
        
        switch level {
        case .allow:
            completion(true)
        case .ask:
            // 显示确认对话框
            showConfirmationDialog(for: action, completion: completion)
        case .never:
            completion(false)
        }
    }
    
    private func showConfirmationDialog(for action: String, completion: @escaping (Bool) -> Void) {
        // 实现确认对话框（UI 层）
        // 这里只是示例，实际需要在 UI 层实现
        completion(false)
    }
    
    /// 更新权限配置
    public func updatePermissions(_ permissions: AgentPermissions) {
        lock.lock()
        defer { lock.unlock() }
        self.permissions = permissions
    }
    
    /// 获取当前权限配置
    public func getPermissions() -> AgentPermissions {
        lock.lock()
        defer { lock.unlock() }
        return permissions
    }
}
