# AppFactory 架构设计

## 模块分层

```
┌─────────────────────────────────────┐
│         Application Layer           │  ← 你的 App
├─────────────────────────────────────┤
│         Feature Layer               │  ← 业务模块（按需组装）
├─────────────────────────────────────┤
│    AppFactoryUI (UI Layer)          │
│    ├─ DesignSystem                  │
│    ├─ Components (Dialog/Toast/...) │
│    ├─ LayoutKit / AnimationKit      │
│    ├─ ImageLoader / Router          │
│    └─ RichTextKit                   │
├─────────────────────────────────────┤
│    AppFactoryCore (Core Layer)      │
│    ├─ Networking / Persistence      │
│    ├─ Logging / Keychain            │
│    ├─ Analytics / DI                │
│    ├─ CrashReporter / AppState      │
│    ├─ ResourceLoader / ReactiveKit  │
│    ├─ MessageBus / AOPKit           │
│    └─ LaunchKit                     │
├─────────────────────────────────────┤
│    AppFactoryDebug (Debug Layer)    │
│    ├─ DebugPanel                    │
│    ├─ NetworkInspector              │
│    └─ PerformanceMonitor            │
├─────────────────────────────────────┤
│    AppFactoryTemplates              │
│    ├─ BasicApp / TabBarApp          │
│    └─ NavigationApp                 │
└─────────────────────────────────────┘
```

## 按需组装

根据业务需求选择模块组合：

### 最小 App（工具类）
```swift
dependencies: [
    .DI, .Persistence, .Logging
]
```

### 社交 App
```swift
dependencies: [
    // Core
    .Networking, .Persistence, .Logging, .Keychain,
    .Analytics, .DI, .CrashReporter, .AppState,
    .ReactiveKit, .MessageBus,
    // UI
    .DesignSystem, .Components, .ImageLoader, .Router,
    .LayoutKit, .AnimationKit
]
```

### 内容 App
```swift
dependencies: [
    // Core
    .Networking, .Persistence, .Logging,
    .Analytics, .DI, .CrashReporter,
    .ResourceLoader,
    // UI
    .DesignSystem, .Components, .ImageLoader,
    .Router, .RichTextKit
]
```

## 扩展新模块

### 1. 在对应 Package 中添加目录
```
Packages/AppFactoryCore/Sources/MyNewModule/
```

### 2. 定义协议
```swift
public protocol MyService {
    func doSomething() async throws -> Result
}
```

### 3. 提供实现
```swift
public final class DefaultMyService: MyService {
    public func doSomething() async throws -> Result { ... }
}
```

### 4. 注册到 Package.swift
```swift
.library(name: "MyNewModule", targets: ["MyNewModule"]),
.target(name: "MyNewModule", path: "Sources/MyNewModule"),
.testTarget(name: "MyNewModuleTests", dependencies: ["MyNewModule"])
```

### 5. 编写测试，目标覆盖率 ≥ 80%

## 启动任务配置

```swift
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions ...) -> Bool {
        Task {
            await AppBootstrap()
                .add(CrashReporterTask())
                .add(AnalyticsTask())
                .add(NetworkSetupTask())
                .launch()
        }
        return true
    }
}
```

## 模块间通信

使用 MessageBus 解耦：
```swift
// 定义消息
struct UserLoggedIn: Message {
    let userId: String
}

// 发布
await MessageBus.shared.publish(UserLoggedIn(userId: "123"))

// 订阅
await MessageBus.shared.subscribe(UserLoggedIn.self) { msg in
    print("User logged in: \(msg.userId)")
}
```
