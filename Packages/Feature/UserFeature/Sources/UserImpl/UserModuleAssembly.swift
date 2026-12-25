import Foundation
import UserInterface

/// 用户模块装配器
///
/// 在应用启动时，由 AppAssembly 调用此方法注册用户服务。
///
/// ## 使用示例
///
/// ```swift
/// // 在 AppDelegate 或 @main App 中
/// AppAssembly.bootstrap(modules: [
///     UserModuleAssembly.self,
///     // ... 其他模块
/// ])
/// ```
public enum UserModuleAssembly {
    /// 模块名称
    public static let name = "UserModule"
    
    /// 创建用户服务实例
    public static func createService() -> any UserServiceProtocol {
        UserServiceImpl()
    }
}
