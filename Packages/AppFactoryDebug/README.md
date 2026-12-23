# AppFactoryDebug

AppFactoryDebug 是 iOS 应用的调试工具集，包含三个核心模块：

- **DebugPanel** - 浮动调试面板，提供快速访问各种调试工具
- **NetworkInspector** - 网络请求检查器，捕获和记录所有网络流量
- **PerformanceMonitor** - 性能监控器，实时追踪 FPS、内存和 CPU 使用率

## 要求

- iOS 13.0+
- macOS 10.15+
- Swift 5.9+

## 安装

### Swift Package Manager

在 Xcode 中：File → Add Packages，输入仓库 URL，选择 AppFactoryDebug 包。

或在 `Package.swift` 中添加：

```swift
dependencies: [
    .package(url: "https://github.com/your-repo/AppFactoryDebug.git", from: "1.0.0")
]
```

## 使用方法

### DebugPanel

```swift
import DebugPanel

// 显示调试面板
DebugPanel.shared.show()

// 隐藏调试面板
DebugPanel.shared.hide()

// 切换显示状态
DebugPanel.shared.toggle()
```

调试面板包含以下内置工具：
- **Environment** - 查看应用环境信息（Bundle ID、版本、系统等）
- **Cache** - 清除应用缓存（UserDefaults、FileManager）
- **Logs** - 查看应用日志

### NetworkInspector

```swift
import NetworkInspector

// 启用网络检查
NetworkInspector.shared.enable()

// 安装 URL 拦截器（自动捕获所有网络请求）
NetworkInspector.install()

// 获取所有请求记录
let requests = NetworkInspector.shared.getAllRequests()

// 清除请求记录
NetworkInspector.shared.clearRequests()

// 设置代理监听请求事件
NetworkInspector.shared.delegate = self

// 不再需要时卸载拦截器
NetworkInspector.uninstall()
```

实现 `NetworkInspectorDelegate` 协议：

```swift
extension YourClass: NetworkInspectorDelegate {
    func networkInspector(_ inspector: NetworkInspector, didStartRequest request: NetworkRequest) {
        print("开始请求: \(request.url)")
    }
    
    func networkInspector(_ inspector: NetworkInspector, didFinishRequest request: NetworkRequest) {
        print("完成请求: \(request.url), 状态码: \(request.response?.statusCode ?? 0)")
    }
    
    func networkInspector(_ inspector: NetworkInspector, didFailRequest request: NetworkRequest, error: Error) {
        print("请求失败: \(request.url), 错误: \(error)")
    }
}
```

### PerformanceMonitor

```swift
import PerformanceMonitor

// 开始性能监控
PerformanceMonitor.shared.start()

// 停止性能监控
PerformanceMonitor.shared.stop()

// 获取当前性能指标
let metrics = PerformanceMonitor.shared.getCurrentMetrics()
print("FPS: \(metrics.fps), 内存: \(metrics.memory)MB, CPU: \(metrics.cpu)%")

// 显示浮动性能监控视图
PerformanceMonitor.showOverlay()

// 隐藏浮动视图
PerformanceMonitor.hideOverlay()

// 设置代理监听性能指标更新
PerformanceMonitor.shared.delegate = self
```

实现 `PerformanceMonitorDelegate` 协议：

```swift
extension YourClass: PerformanceMonitorDelegate {
    func performanceMonitor(_ monitor: PerformanceMonitor, didUpdate metrics: PerformanceMetrics) {
        print("FPS: \(metrics.fps), 内存: \(metrics.memory)MB, CPU: \(metrics.cpu)%")
    }
}
```

## 在 DEBUG 模式下自动启用

推荐在 App Delegate 中根据 DEBUG 配置自动启用调试工具：

```swift
import UIKit
import DebugPanel
import NetworkInspector
import PerformanceMonitor

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        
        #if DEBUG
        // 启用网络检查
        NetworkInspector.shared.enable()
        NetworkInspector.install()
        
        // 开始性能监控
        PerformanceMonitor.shared.start()
        
        // 可选：显示调试面板
        // DebugPanel.shared.show()
        #endif
        
        return true
    }
}
```

## 注意事项

- 这些工具仅应在开发阶段使用，生产环境不应包含调试代码
- NetworkInspector 的 URLProtocol 拦截可能会影响某些网络库的行为
- PerformanceMonitor 的 CPU 监控有一定性能开销
- 建议在应用启动时启用这些工具，避免中途启停导致数据不准确

## License

MIT
