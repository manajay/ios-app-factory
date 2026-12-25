# iOS App Factory

一个模块化的 iOS 应用开发框架，提供完整的基础设施、UI 组件、调试工具和项目模板。

## 🏗️ 架构概览

```
┌─────────────────────────────────────────┐
│         Application Layer               │  ← 你的应用
├─────────────────────────────────────────┤
│         Feature Layer                   │  ← 业务功能模块
├─────────────────────────────────────────┤
│      AppFactoryUI (UI Layer)            │  ← UI 组件和设计系统
│      AppFactoryDebug (Debug Layer)      │  ← 调试和监控工具
├─────────────────────────────────────────┤
│      AppFactoryCore (Core Layer)        │  ← 核心基础设施
├─────────────────────────────────────────┤
│      AppFactoryTemplates                │  ← 项目模板和脚手架
└─────────────────────────────────────────┘
```

## 📦 模块组成

### 1. AppFactoryCore - 核心基础设施

提供应用开发所需的基础能力：

- **Networking** - 网络请求封装
- **Persistence** - 数据持久化（SQL + UserDefaults）
- **Logging** - 文件日志系统
- **Keychain** - 安全存储
- **Analytics** - 数据埋点
- **DI** - 依赖注入容器
- **CrashReporter** - 崩溃监控与上报
- **AppState** - 集中式应用状态管理
- **ResourceLoader** - 资源加载（Bundle/远程/缓存）
- **ReactiveKit** - 响应式编程（Observable/Signal/Disposable）
- **MessageBus** - 消息总线（类型安全的发布/订阅）
- **AOPKit** - 面向切面编程（方法交换/切面拦截）
- **LaunchKit** - 启动任务框架（优先级调度/依赖解析）
- **ServiceRegistry** - 服务注册表（Protocol-Service 跨模块通信）

✅ **状态**：已完成，15 个模块全部可用，85+ 个单元测试全部通过

### 2. AppFactoryUI - UI 组件库

提供可复用的 UI 组件和设计系统：

- **DesignSystem** - 设计系统（颜色、字体、间距、主题）
- **Components** - 通用 UI 组件（按钮、卡片、Toast、Loading、Dialog、ActionSheet）
- **ImageLoader** - 图片加载（基于 Kingfisher）
- **Router** - 路由系统（URL scheme 导航）
- **LayoutKit** - 布局 DSL（基于 NSLayoutAnchor 的约束封装）
- **AnimationKit** - 动画库（弹簧动画、关键帧动画、转场动画）
- **RichTextKit** - 富文本（Markdown 解析、AttributedString 扩展）

✅ **状态**：已完成，7 个模块全部可用

### 3. AppFactoryDebug - 调试工具集

提供开发和调试阶段的工具：

- **DebugPanel** - 浮动调试面板
- **NetworkInspector** - 网络请求监控
- **PerformanceMonitor** - 性能监控（FPS、内存、CPU）

✅ **状态**：已完成，iOS 模拟器构建通过

### 4. AppFactoryTemplates - 项目模板

提供快速创建新项目的模板和工具：

- **BasicApp** - 单页面应用模板
- **TabBarApp** - TabBar 应用模板
- **NavigationApp** - 导航应用模板
- **create-project.sh** - 项目创建脚本

✅ **状态**：已完成，包含 3 个项目模板

## 🚀 快速开始

### 创建新项目

```bash
# 进入模板目录
cd Packages/AppFactoryTemplates/Scripts

# 创建新项目（使用 basic 模板）
./create-project.sh MyApp basic

# 或使用 tabbar 模板
./create-project.sh MyTabApp tabbar

# 或使用 navigation 模板
./create-project.sh MyNavApp navigation
```

### 项目结构

创建的项目将包含以下结构：

```
MyApp/
├── MyApp/
│   ├── AppDelegate.swift
│   ├── ViewController.swift
│   ├── Info.plist
│   └── Assets.xcassets/
├── MyApp.xcodeproj/
└── Package.swift
```

### 构建项目

```bash
# 进入项目目录
cd MyApp

# 使用 xcodegen 生成 Xcode 项目（首次）
xcodegen

# 构建项目
xcodebuild -workspace MyApp.xcworkspace \
           -scheme MyApp \
           -destination 'platform=iOS Simulator,name=iPhone 15' \
           build

# 或在 Xcode 中打开
open MyApp.xcworkspace
```

## 📋 使用指南

### AppFactoryCore 使用示例

#### 网络请求

```swift
import Networking

let client = APIClient(baseURL: URL(string: "https://api.example.com")!)
let request = APIRequest(path: "/users", method: .get)

do {
    let response: [User] = try await client.send(request)
    print("Users: \(response)")
} catch {
    print("Error: \(error)")
}
```

#### 数据持久化

```swift
import Persistence

// 保存数据
try await PersistentStorage.shared.set("value", forKey: "key")

// 读取数据
let value: String? = try await PersistentStorage.shared.get(forKey: "key")
```

#### 依赖注入

```swift
import DI

// 注册依赖
DIContainer.shared.register(NetworkClient.self) {
    APIClient(baseURL: URL(string: "https://api.example.com")!)
}

// 解析依赖
let client: NetworkClient = DIContainer.shared.resolve(NetworkClient.self)
```

### AppFactoryCore 高级模块

#### 启动任务框架

```swift
import LaunchKit

// 定义启动任务
final class AnalyticsTask: LaunchTask {
    let id = "analytics"
    let priority: LaunchPriority = .high

    func execute() async {
        // Initialize analytics SDK
    }
}

// 使用 AppBootstrap 链式注册并启动
Task {
    await AppBootstrap()
        .add(AnalyticsTask())
        .add(NetworkSetupTask())
        .launch()
}
```

#### 服务注册表（Protocol-Service 跨模块通信）

```swift
import ServiceRegistry

// 1. 定义服务协议
protocol UserServiceProtocol {
    func getUser(id: String) async throws -> UserDTO
}

// 2. 实现服务
final class UserServiceImpl: UserServiceProtocol {
    func getUser(id: String) async throws -> UserDTO { ... }
}

// 3. 定义模块装配
enum UserModule: ModuleAssembly {
    static var name: String { "UserModule" }
    static var dependencies: [ModuleAssembly.Type] { [NetworkModule.self] }
    
    static func assemble(services: ServiceRegistry) {
        services.register(UserServiceProtocol.self, lifecycle: .userScoped) {
            UserServiceImpl()
        }
    }
}

// 4. 应用启动时装配
AppAssembly.bootstrap(modules: [
    NetworkModule.self,
    UserModule.self
])

// 5. 在其他模块中解析使用
if let userService = ServiceRegistry.shared.resolve(UserServiceProtocol.self) {
    let user = try await userService.getUser(id: "123")
}

// 6. 用户登出时清空 userScoped 服务
AppAssembly.onUserLogout()
```

#### 崩溃监控

```swift
import CrashReporter

// 使用内存实现（测试/开发）
let reporter = InMemoryCrashReporter()
await reporter.start()

// 使用原生实现（生产环境）
let reporter = NativeCrashReporter(config: CrashReporterConfig(
    maxBreadcrumbs: 100,
    sampleRate: 1.0
))
await reporter.start()

// 记录非致命错误
await reporter.recordError(MyError.networkFailed)

// 记录面包屑上下文
await reporter.recordBreadcrumb(message: "User tapped login", category: "action")
```

#### 状态管理

```swift
import AppState

// 定义应用状态
struct AppModel {
    var isLoggedIn = false
    var username: String = ""
    var theme: String = "light"
}

// 创建状态容器
let store = AppStateStore(initialState: AppModel())

// 更新状态
await store.update { $0.isLoggedIn = true }
await store.update { $0.username = "John" }

// 观察状态变化
let token = await store.observe { state in
    print("State changed: \(state)")
}
```

### AppFactoryUI 使用示例

#### 设计系统

```swift
import DesignSystem

// 使用颜色
view.backgroundColor = DS.Color.primary

// 使用字体
label.font = DS.Font.title

// 使用间距
stackView.spacing = DS.Spacing.md
```

#### UI 组件

```swift
import Components

// 按钮
let button = DSButton(title: "Click Me", style: .primary)
button.addAction { print("Tapped!") }

// Toast
DSToast.show("Success!", in: view, duration: 2.0)

// Loading
let loading = DSLoadingView()
loading.startAnimating()

// Dialog
let dialog = DSDialog(
    title: "Confirm",
    message: "Are you sure?",
    actions: [
        DSDialog.Action(title: "Cancel", style: .cancel),
        DSDialog.Action(title: "Delete", style: .destructive) {
            print("Deleted!")
        }
    ]
)
dialog.show(in: view)

// ActionSheet
let sheet = DSActionSheet(
    title: "Options",
    items: [
        DSActionSheet.Item(title: "Share", icon: "square.and.arrow.up"),
        DSActionSheet.Item(title: "Delete", icon: "trash", style: .destructive),
        DSActionSheet.Item(title: "Cancel", style: .cancel)
    ]
)
sheet.show(in: view)
```

#### 图片加载

```swift
import ImageLoader

let imageView = UIImageView()
imageView.loadImage(
    url: URL(string: "https://example.com/image.jpg")!,
    placeholder: UIImage(named: "placeholder"),
    completion: { result in
        // 加载完成
    }
)
```

#### 路由

```swift
import Router

// 注册路由
Router.shared.register("/user/:id") { parameters in
    let id = parameters["id"]
    return UserViewController(userID: id)
}

// 导航
Router.shared.navigate(to: "/user/123")

// 带元数据的导航（需要登录）
var navigation = RouterNavigation(
    path: "/profile",
    metadata: RouteMetadata(requiresAuth: true)
)
Router.shared.navigate(navigation)
```

#### 路由拦截器（四态模型）

```swift
import Router

// 1. 登录门禁拦截器（suspend/resume 模式）
let authInterceptor = AuthInterceptor(
    isLoggedIn: { AuthService.shared.isLoggedIn },
    presentLogin: { resume in
        LoginPresenter.show { success in
            if success { resume() }  // 登录成功，继续原导航
        }
    }
)
Router.shared.addInterceptor(authInterceptor)

// 2. 灰度降级拦截器（redirect 模式）
let grayInterceptor = GrayReleaseInterceptor(
    pathsToCheck: ["/checkout"],
    isFeatureEnabled: { FeatureFlags.isEnabled("new_checkout") },
    fallbackPath: "/web/checkout"  // 原生页崩溃 → Web 兜底
)
Router.shared.addInterceptor(grayInterceptor)

// 3. 权限检查拦截器
let permInterceptor = PermissionInterceptor(
    currentUserRole: { AuthService.shared.currentUser?.role },
    presentAccessDenied: { message in
        showAlert(message)
    }
)
Router.shared.addInterceptor(permInterceptor)

// 拦截器优先级（越高越先执行）
// authentication = 100
// permission = 200
// grayRelease = 300
// logging = 999
```

### AppFactoryDebug 使用示例

#### 启用调试面板

```swift
import DebugPanel

// 在 DEBUG 模式下启用
#if DEBUG
DebugPanel.shared.show()
#endif
```

#### 网络监控

```swift
import NetworkInspector

// 启用监控
NetworkInspector.shared.enable()

// 查看请求
let requests = NetworkInspector.shared.requests
```

#### 性能监控

```swift
import PerformanceMonitor

// 启用 FPS 监控
PerformanceMonitor.shared.startFPSMonitor()

// 启用内存监控
PerformanceMonitor.shared.startMemoryMonitor()
```

## 🧪 测试

### 运行所有测试

```bash
# AppFactoryCore 测试
cd Packages/AppFactoryCore
swift test

# AppFactoryUI 测试
cd Packages/AppFactoryUI
xcodebuild test -scheme AppFactoryUI-Package \
                -destination 'platform=iOS Simulator,name=iPhone 15'
```

### 测试覆盖

- **AppFactoryCore**: 55 个测试 ✅
- **AppFactoryUI**: 25 个测试 ✅

## 📐 架构设计

详细架构设计请参考 [ARCHITECTURE.md](./ARCHITECTURE.md)。

### 分层架构

- **Core Layer** - 提供基础能力，不依赖 UI
- **UI Layer** - 提供 UI 组件，依赖 Core
- **Debug Layer** - 提供调试工具，依赖 Core 和 UI
- **Templates** - 提供项目模板，集成所有层

### 模块化设计

- 每个模块都是独立的 Swift Package
- 模块之间通过 SPM 依赖管理
- 支持独立开发、测试和发布

### 依赖关系

```
AppFactoryTemplates
    ↓
AppFactoryDebug → AppFactoryUI → AppFactoryCore
```

## 🔧 系统要求

- **iOS**: 15.0+
- **Swift**: 5.9+
- **Xcode**: 15.0+
- **macOS**: 12.0+（用于开发）

## 📝 开发计划

### Phase 1: Core Layer ✅
- [x] Networking
- [x] Persistence
- [x] Logging
- [x] Keychain
- [x] Analytics
- [x] DI
- [x] CrashReporter
- [x] AppState
- [x] ResourceLoader

### Phase 2: UI Layer ✅
- [x] DesignSystem
- [x] Components
- [x] ImageLoader
- [x] Router

### Phase 6: UI Enhancement ✅
- [x] LayoutKit - Layout DSL
- [x] AnimationKit - Spring/Keyframe/Transition animations
- [x] RichTextKit - Markdown parsing and rendering

### Phase 7: Advanced Features ✅
- [x] ReactiveKit - Observable/Signal/Disposable reactive primitives
- [x] MessageBus - Actor-based type-safe pub/sub message bus
- [x] AOPKit - Method swizzling and aspect-oriented programming

### Phase 8: Dialog Components & Launch Framework ✅
- [x] DSDialog - Configurable alert dialog with actions
- [x] DSActionSheet - Bottom action sheet with icons
- [x] LaunchKit - Launch task framework with priority scheduling and dependency resolution
- [x] ARCHITECTURE.md - Module assembly guide

### Phase 9: ServiceRegistry (Protocol-Service 跨模块通信) ✅
- [x] ServiceProtocol - 服务协议标记
- [x] ServiceLifecycle - 生命周期管理
- [x] ServiceRegistry - 服务注册表（线程安全）
- [x] ModuleAssembly - 模块装配协议
- [x] AppAssembly - 装配根（拓扑排序 + 启动自检）
- [x] 单元测试（8/8 通过）

### Phase 10: 拦截式 Router (四态模型) ✅
- [x] InterceptorResult 四态：proceed / redirect / suspend / reject
- [x] RouteMetadata - 路由元数据（requiresAuth / requiredRole / featureFlag）
- [x] AuthInterceptor - 登录门禁（suspend/resume 模式）
- [x] GrayReleaseInterceptor - 灰度降级（redirect 模式）
- [x] PermissionInterceptor - 权限检查
- [x] LoggingInterceptor - 日志记录
- [x] InterceptorPriority 常量
- [x] 向后兼容（.continue → .proceed, .block → .reject）

### Phase 11: CI 反模式检查 ✅
- [x] check-component-anti-patterns.sh 脚本
- [x] 检查胖接口（Interface 层完整 Entity）
- [x] 检查巨型 CommonKit（文件数/代码行数）
- [x] 检查循环依赖（DAG 验证）
- [x] 检查 userScoped 服务清理

### Phase 12: 示例 Feature 模块 ✅
- [x] UserFeature 模块（Interface + Impl 分离）
- [x] UserDTO 最小投影（避免胖接口）
- [x] UserServiceProtocol 服务协议
- [x] UserServiceImpl 实现
- [x] UserModuleAssembly 装配器
- [x] 单元测试（3/3 通过）

### Phase 13: 完整文档 ✅
- [x] COMPONENT_ARCHITECTURE.md - 架构设计文档
- [x] COMPONENT_BEST_PRACTICES.md - 最佳实践指南
- [x] UserFeature/README.md - 示例模块说明
- [x] ios-modular-architecture 技能文档

### Phase 3: Debug Layer ✅
- [x] DebugPanel
- [x] NetworkInspector
- [x] PerformanceMonitor

### Phase 4: Templates ✅
- [x] BasicApp Template
- [x] TabBarApp Template
- [x] NavigationApp Template
- [x] Project Creation Script

## 🎯 下一步计划

### 短期目标
- [ ] 添加 Feature Layer 示例模块
- [ ] 创建完整的示例应用
- [ ] 添加更多 UI 组件
- [ ] 完善文档和教程

### 长期目标
- [ ] 支持 SwiftUI
- [ ] 添加代码生成工具
- [ ] 创建组件库文档站点
- [ ] 支持多平台（macOS, tvOS, watchOS）

## 🤝 贡献

欢迎贡献代码！请遵循以下原则：

1. 保持模块化设计
2. 编写单元测试
3. 更新相关文档
4. 遵循 Swift 编码规范

## 📄 许可证

MIT License

## 📧 联系方式

如有问题或建议，欢迎提 Issue 或 PR。

---

**iOS App Factory** - 构建高质量 iOS 应用的完整工具链
