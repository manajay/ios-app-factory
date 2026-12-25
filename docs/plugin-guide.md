# 插件开发指南

## 概述

插件 (Plugin) 是独立于业务模块的可扩展能力单元。与 FeatureModule 的区别：

| | FeatureModule | Plugin |
|---|---|---|
| 加载方式 | 编译时集成 | 运行时动态加载/卸载 |
| 主要用途 | 业务功能 (Chat, Feed) | 基础能力 (Analytics, Crash) |
| 注册方式 | AppContext.registerModule | PluginManager.register |
| 路由 | 有 (RouteRegistry) | 无 |
| 消息 | 通过 MessageBus | 通过 PluginMessage |

## 实现步骤

### 1. 定义 Plugin

```swift
import DI

final class AnalyticsPlugin: Plugin {
    static let identifier = "analytics"
    static let version = "1.0.0"
    static let priority = 100        // 加载优先级 (越高越先加载)
    static let dependencies: [String] = []  // 依赖的其他插件

    func onLoad(context: PluginContext) {
        let apiKey: String? = context.value(forKey: "apiKey")
        // 初始化 SDK
    }

    func onUnload() {
        // 清理资源
    }

    func onMessage(_ message: PluginMessage) -> PluginMessage? {
        switch message.type {
        case "track":
            // 处理埋点消息
            return nil
        case "getStats":
            return PluginMessage(
                type: "stats",
                sender: Self.identifier,
                payload: ["eventCount": 42]
            )
        default:
            return nil
        }
    }
}
```

### 2. 注册和加载

```swift
// 在 AppBootstrap 中
let manager = PluginManager.shared

// 注册 (带配置)
try manager.register(
    AnalyticsPlugin(),
    configuration: ["apiKey": "xxx", "enabled": true]
)

// 加载所有 (自动按 priority 和 dependencies 排序)
try manager.loadAll()
```

### 3. 跨插件通信

```swift
// 发送消息到指定插件
let response = manager.send(PluginMessage(
    type: "track",
    sender: "bootstrap",
    payload: ["event": "app_launch"],
    target: "analytics"   // 目标插件
))

// 广播到所有已加载插件
manager.broadcast(PluginMessage(
    type: "languageChanged",
    sender: "app",
    payload: ["language": "zh-Hans"]
))
```

### 4. 查询插件状态

```swift
manager.plugin("analytics")     // 获取插件实例
manager.isLoaded("analytics")   // 是否已加载
manager.state("analytics")      // .registered / .loaded / .error
manager.loadedIdentifiers       // 所有已加载的插件 ID
```

## 优先级约定

| Priority | 用途 | 示例 |
|----------|------|------|
| 200+ | 最高优先级，基础能力 | CrashReporter |
| 100-199 | 核心能力 | Analytics, Logger |
| 50-99 | 通用能力 | Performance, APM |
| 0-49 | 可选能力 | 第三方集成 |

## 动态加载 (高级)

```swift
// 从 Bundle 动态加载插件
let bundle = Bundle(path: "/path/to/Plugin.bundle")!
try manager.loadBundle(bundle)
```
