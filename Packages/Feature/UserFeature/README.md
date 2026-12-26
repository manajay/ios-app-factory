# UserFeature - 示例业务模块

展示如何在 ios-app-factory 中创建符合组件化架构的业务模块。

## 📦 模块结构

```
UserFeature/
├── Package.swift
├── Sources/
│   ├── UserInterface/          # Interface 层（其他模块依赖）
│   │   ├── UserDTO.swift       # 最小 DTO 投影
│   │   └── UserServiceProtocol.swift
│   └── UserImpl/               # Impl 层（只有装配根依赖）
│       ├── UserServiceImpl.swift
│       └── UserModuleAssembly.swift
└── Tests/
    └── UserFeatureTests/
```

## 🎯 设计原则

### 1. Interface 层只放最小 DTO

```swift
// ✅ 正确：只包含其他模块需要的字段
public struct UserDTO: Codable, Sendable, Equatable {
    public let id: String
    public let nickname: String
    public let avatarURL: String?
}

// ❌ 错误：包含完整 Entity
public struct User: Codable {
    // 50 个字段...
}
```

### 2. 服务协议遵循依赖反转

```swift
// 其他模块依赖协议，不依赖实现
protocol UserServiceProtocol: Sendable {
    func getUser(id: String) async throws -> UserDTO
    func updateUser(_ user: UserDTO) async throws
    func getCurrentUser() async throws -> UserDTO?
    func logout() async
}
```

### 3. 实现细节封装在 Impl 层

```swift
// 内部实现，其他模块不直接依赖
final class UserServiceImpl: UserServiceProtocol {
    // 实现细节...
}
```

## 🚀 使用方式

### 1. 在 AppAssembly 中注册

```swift
// 在 AppDelegate 或 @main App 中
ServiceRegistry.shared.register(UserServiceProtocol.self, lifecycle: .userScoped) {
    UserModuleAssembly.createService()
}
```

### 2. 在其他模块中解析使用

```swift
import UserInterface

if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
    let user = try await userService.getUser(id: "123")
    print("User: \(user.nickname)")
}
```

### 3. 用户登出时清理

```swift
// 在登出逻辑中调用
AppAssembly.onUserLogout()
```

## 🧪 测试

```bash
cd Packages/Feature/UserFeature
swift test
```

## 📚 参考

- [组件化最佳实践](../../docs/COMPONENT_BEST_PRACTICES.md)
- [组件化架构文档](../../docs/COMPONENT_ARCHITECTURE.md)
- [ServiceRegistry 模块](../../Packages/Core/Sources/ServiceRegistry/)

## 💡 创建新业务模块

复制此模块结构，替换 `User` 为你的业务名称：

1. 创建 `YourInterface/` - 定义 DTO 和协议
2. 创建 `YourImpl/` - 实现服务和装配器
3. 创建 `YourFeatureTests/` - 编写单元测试
4. 在 AppAssembly 中注册服务
5. 在其他模块中通过协议解析使用

---

**最后更新**: 2026-12-26
