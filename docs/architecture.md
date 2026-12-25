# 架构设计文档

## 概述

iOS App Factory 采用 **Library + App Shells** 分层架构（借鉴 Telegram iOS/Android），支持通过脚手架一键生成定制化 iOS 应用。

## 架构分层

```
┌──────────────────────────────────────────────────┐
│                  Apps/ (宿主应用)                 │
│  ┌────────────────────────────────────────────┐  │
│  │  Features/  (业务模块 - Controller→Page→Component) │
│  │  Services/  (横切服务 - Network/Storage/Auth)     │
│  │  Bootstrap/ (启动编排 - Module/Plugin/Widget 注册) │
│  └────────────────────────────────────────────┘  │
├──────────────────────────────────────────────────┤
│               Packages/ (可复用组件)              │
│  Core/   UI/   Debug/   Media/   Templates/       │
└──────────────────────────────────────────────────┘
```

## 核心设计模式

### 1. Controller → Page → Component

借鉴 Telegram iOS 的 Controller → Node → Item 模式：

```
Controller (UIViewController)
  ├── 导航管理
  ├── 生命周期转发
  └── ViewModel 绑定
        ↓
Page (Page 协议)
  ├── 页面标识
  ├── onPageAppear / onPageDisappear / onPageDestroy
  └── ViewModel 引用
        ↓
Component (UIView 组件)
  ├── 可复用 UI 元素
  └── 数据绑定
```

### 2. FeatureModule 协议

每个业务模块实现 `FeatureModule` 协议：

```swift
protocol FeatureModule {
    static var identifier: String { get }
    static var dependencies: [String] { get }
    func registerServices(in container: Container)
    func registerRoutes(in registry: RouteRegistering)
    func onActivate()
    func onDeactivate()
}
```

### 3. AppContext (轻量 Service Locator)

借鉴 Telegram iOS 的 AccountContext，通过 DI Container 实现：

```swift
AppContext.shared
  ├── service(ChatService.self)      // 类型安全的服务获取
  ├── registerModule(ChatModule())    // 模块注册
  ├── activateModule("chat")          // 模块激活
  └── routeRegistry                   // 路由注册表
```

### 4. 插件系统 (Plugin)

独立于 FeatureModule，支持运行时加载/卸载：

```swift
protocol Plugin {
    static var identifier: String { get }
    static var priority: Int { get }
    static var dependencies: [String] { get }
    func onLoad(context: PluginContext)
    func onMessage(_ message: PluginMessage) -> PluginMessage?
}
```

### 5. Widget 挂件系统

模块化能力声明与发现：

```swift
protocol Widget {
    static var identifier: String { get }
    var capabilities: [WidgetCapability] { get }
    func onLoad(context: WidgetContext)
    func onEvent(_ event: WidgetEvent)
}
```

## 模块间通信

| 场景 | 机制 | 示例 |
|------|------|------|
| 页面跳转 | URL Router | `router.navigate(to: "/chat/123")` |
| 跨模块数据 | DI Container | `context.service(ChatService.self)` |
| 事件通知 | MessageBus | `bus.publish(NewMessage(...))` |
| 插件通信 | PluginManager | `manager.send(PluginMessage(...))` |
| 挂件 | WidgetRegistry | `registry.broadcast(.refresh)` |

## Package 依赖关系

```
Core (Foundation, Network, Storage, DI, ReactiveKit, MessageBus, Localization, ...)
  ↑
UI (Components, Router, SwipeKit, DesignSystem, ...)
  ↑
Media (VideoPlayer, ColorManagement, ...)
  ↑
Apps/Telegram (Features, Services, Bootstrap)
```

## 启动流程

```
AppDelegate
  │
  ├── 1. Localization 初始化
  │
  ├── 2. Plugin 注册 + 加载 (按 priority 排序)
  │      ├── CrashReporterPlugin (priority: 200)
  │      └── AnalyticsPlugin     (priority: 100)
  │
  ├── 3. FeatureModule 注册 + 激活
  │      ├── ChatModule
  │      └── FeedModule
  │
  ├── 4. Widget 注册 + 加载
  │      └── StatsWidget
  │
  └── 5. 显示 Root ViewController
```

## 扩展指南

### 添加新的业务模块

1. 在 `Apps/<App>/Features/` 下创建目录
2. 实现 `FeatureModule` 协议
3. 按 Controller → Page → Component 结构组织代码
4. 在 `AppBootstrap` 中注册模块

### 添加新的插件

1. 实现 `Plugin` 协议
2. 在 `AppBootstrap` 中注册和配置
3. 通过 `PluginManager` 进行跨插件通信

### 添加新的挂件

1. 实现 `Widget` 协议
2. 声明 `capabilities`
3. 在 `WidgetRegistry` 注册
