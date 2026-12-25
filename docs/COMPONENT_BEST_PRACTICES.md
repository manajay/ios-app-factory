# iOS 组件化最佳实践

> 基于《iOS 组件化与跨模块解耦架构》文章和 ios-app-factory 实践总结

## 📖 核心理念

现代 iOS 组件化围绕三个硬指标：

1. **编译期物理隔离** - 越界偷调直接编不过
2. **增量编译不雪崩** - 改实现不连累下游
3. **内部强类型与外部弱类型流量分道** - 90% 内部用 Protocol-Service，10% 外部用 URL Router

## 🏗️ 四层架构

```
┌─────────────────────────────────────────────────────────┐
│  顶层：装配根 (Apps/)                                    │
│  - 唯一看得见所有 Interface + Impl 的胶水壳               │
│  - 显式模块清单装配                                      │
│  - Debug/CI 启动自检                                     │
├─────────────────────────────────────────────────────────┤
│  业务实现层 (Packages/Feature/)                          │
│  - 独立编译 Target，水平隔离                             │
│  - 物理禁止横向 import                                   │
│  - 对外只暴露极薄 ModuleAssembly                         │
├─────────────────────────────────────────────────────────┤
│  通信契约层 (Packages/Core/ServiceRegistry + UI/Router)  │
│  - Interface Targets + ServiceRegistry + AppRouter       │
│  - 内部强类型通道 + 外部弱类型拦截式路由                  │
├─────────────────────────────────────────────────────────┤
│  基础底座层 (Packages/Core/ + UI/)                       │
│  - 绝对单向铁律：永不感知业务概念                         │
│  - 按变更频率纵向切薄                                    │
└─────────────────────────────────────────────────────────┘
```

## 🎯 双通道架构

### 90% 内部通信：Protocol-Service（强类型）

```swift
// 1. 在 Interface 层定义服务协议
protocol UserServiceProtocol: Sendable {
    func getUser(id: String) async throws -> UserDTO
}

// 2. 在 Impl 层实现服务
final class UserServiceImpl: UserServiceProtocol { ... }

// 3. 在 ModuleAssembly 中注册
ServiceRegistry.shared.register(UserServiceProtocol.self, lifecycle: .userScoped) {
    UserServiceImpl()
}

// 4. 在其他模块中解析使用
if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
    let user = try await userService.getUser(id: "123")
}
```

### 10% 外部流量：URL Router（弱类型）

```swift
// URL Router 处理纯字符串 URL（Universal Links、H5 跳转、Banner 点击）
// Handler 解码参数后反调 Protocol-Service

// 带元数据的导航（需要登录）
var navigation = RouterNavigation(
    path: "/profile",
    metadata: RouteMetadata(requiresAuth: true)
)
Router.shared.navigate(navigation)

// 拦截器处理
// - AuthInterceptor: 未登录 → .suspend → 显示登录 → resume 续跳
// - GrayReleaseInterceptor: 功能关闭 → .redirect → Web 兜底
```

## 🚫 三大反模式（Code Review 卡死）

### 1. 胖接口

**问题**：把完整 Entity 塞进 Interface → 改一个字段全量重编

```swift
// ❌ 错误示例
protocol UserServiceProtocol {
    func getUser() -> User  // User 包含 50 个字段
}

// ✅ 正确示例：只放最小 DTO 投影
protocol UserServiceProtocol {
    func getUser() -> UserSummary  // 只含 userID/nickname/avatarURL
}
```

**解法**：Interface 层只放其他模块需要的最小字段投影。

### 2. 巨型 CommonKit

**问题**：万物往一个底层库扔 → 动一行全工程重编

```swift
// ❌ 错误示例
// CommonKit 包含：网络、存储、日志、UI、工具类...

// ✅ 正确示例：按变更频率纵向切薄
// CoreFoundation - 极少变更
// DesignTokens - 设计变更时改动
// NetworkCore - 网络相关
// StorageCore - 存储相关
```

**解法**：按变更频率和职责纵向切分底层库。

### 3. Interface 循环依赖

**问题**：互相引用成环 → 编译报错

```swift
// ❌ 错误示例
// UserModule imports OrderModule
// OrderModule imports UserModule

// ✅ 正确示例：抽取 DomainPrimitives
// UserModule imports DomainPrimitives
// OrderModule imports DomainPrimitives
// DomainPrimitives 包含共享的 DTO 和协议
```

**解法**：抽取独立的 DomainPrimitives 模块，保证 DAG（有向无环图）。

## 📦 服务生命周期

| 生命周期 | 适用场景 | 清理时机 |
|---------|---------|---------|
| `.singleton` | 无状态全局设施（Logger、Analytics） | 应用结束 |
| `.userScoped` | 绑定当前登录账号（UserService、OrderService） | **用户登出时必须清空** |
| `.transient` | 需要独立状态（ViewModel、Request） | 自动释放 |

```swift
// 用户登出时清空 userScoped 服务
AppAssembly.onUserLogout()
```

## 🔧 拦截式 Router（四态模型）

```swift
enum InterceptorResult {
    case proceed                    // 继续执行
    case redirect(String)           // 重定向（灰度降级 → Web 兜底）
    case suspend((() -> Void) -> Void) // 挂起（登录门禁 → resume 续跳）
    case reject                     // 拒绝
}
```

### 内置拦截器

| 拦截器 | 优先级 | 用途 |
|-------|-------|------|
| `AuthInterceptor` | 100 | 登录门禁（suspend/resume） |
| `PermissionInterceptor` | 200 | 权限检查 |
| `GrayReleaseInterceptor` | 300 | 灰度降级（redirect） |
| `LoggingInterceptor` | 999 | 日志记录 |

## 📋 模块创建清单

创建新业务模块时，按以下步骤：

### 1. 创建模块结构

```
Packages/Feature/YourFeature/
├── Package.swift
├── Sources/
│   ├── YourInterface/          # Interface 层
│   │   ├── YourDTO.swift       # 最小 DTO 投影
│   │   └── YourServiceProtocol.swift
│   └── YourImpl/               # Impl 层
│       ├── YourServiceImpl.swift
│       └── YourModuleAssembly.swift
└── Tests/
    └── YourFeatureTests/
```

### 2. Package.swift 配置

```swift
let package = Package(
    name: "YourFeature",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "YourInterface", targets: ["YourInterface"]),
        .library(name: "YourImpl", targets: ["YourImpl"])
    ],
    targets: [
        .target(name: "YourInterface", dependencies: []),
        .target(name: "YourImpl", dependencies: ["YourInterface"]),
        .testTarget(name: "YourFeatureTests", dependencies: ["YourImpl", "YourInterface"])
    ]
)
```

### 3. 注册服务

```swift
// 在 AppAssembly.bootstrap 中注册
ServiceRegistry.shared.register(YourServiceProtocol.self, lifecycle: .userScoped) {
    YourServiceImpl()
}
```

### 4. 在其他模块使用

```swift
if let service = ServiceRegistry.shared.resolve(YourServiceProtocol.self) {
    // 使用服务
}
```

## 🔍 CI 检查

运行反模式检查脚本：

```bash
./scripts/check-component-anti-patterns.sh
```

检查内容：
- 胖接口（Interface 层包含完整 Entity）
- 巨型 CommonKit（单模块文件数 > 50 或代码行数 > 5000）
- Interface 循环依赖（互相 import 成环）
- userScoped 服务清理逻辑

## 📚 参考资源

- [iOS 组件化与跨模块解耦架构](https://mp.weixin.qq.com/s/Qymo3Lzz0x1SNUeSxhmdlg)
- [COMPONENT_ARCHITECTURE.md](./COMPONENT_ARCHITECTURE.md) - 详细架构文档
- [UserFeature](../Packages/Feature/UserFeature/) - 示例模块
- `ios-modular-architecture` 技能 - Hermes 技能文档

## 💡 经验总结

### 何时使用 Protocol-Service

- ✅ 模块间业务逻辑调用
- ✅ 需要编译期类型检查
- ✅ 需要单元测试 mock
- ❌ 纯字符串 URL 跳转（用 Router）
- ❌ 跨 App 调用（用 Universal Link）

### 何时使用 URL Router

- ✅ Universal Link / Deep Link
- ✅ H5 跳转原生页
- ✅ 运营 Banner 点击
- ✅ 推送通知跳转
- ❌ 模块间业务调用（用 Protocol-Service）

### 服务生命周期选择

- **singleton**: Logger、Analytics、NetworkClient
- **userScoped**: UserService、OrderService、CartService
- **transient**: ViewModel、Request、Presenter

## 🎓 学习路径

1. 阅读 [COMPONENT_ARCHITECTURE.md](./COMPONENT_ARCHITECTURE.md) 了解架构设计
2. 查看 [UserFeature](../Packages/Feature/UserFeature/) 示例模块
3. 运行 `./scripts/check-component-anti-patterns.sh` 检查现有代码
4. 创建新业务模块时遵循模块创建清单
5. Code Review 时关注三大反模式

---

**最后更新**: 2026-12-26
**维护者**: 工程师 Bot
