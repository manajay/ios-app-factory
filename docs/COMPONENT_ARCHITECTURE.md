# iOS 组件化架构引入方案

> 基于《iOS 组件化与跨模块解耦架构》文章，结合 ios-app-factory 现状制定

## 📖 核心理念

现代 iOS 组件化围绕三个硬指标：
1. **编译期物理隔离** - 越界偷调直接编不过
2. **增量编译不雪崩** - 改实现不连累下游
3. **内部强类型与外部弱类型流量分道**

## 🎯 双通道架构

```
┌─────────────────────────────────────────────────────────┐
│                    90% 内部通信                          │
│              Protocol-Service (强类型)                   │
│                                                         │
│  ServiceProtocol ←→ ServiceRegistry ←→ ServiceImpl      │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                    10% 外部流量                          │
│              URL Router (弱类型)                         │
│                                                         │
│  URL String → Router → Handler → Protocol-Service       │
└─────────────────────────────────────────────────────────┘
```

## 🏗️ 四层架构蓝图

| 层级 | 职责 | ios-app-factory 对应 |
|------|------|---------------------|
| **顶层：装配根** | 唯一看得见所有 Interface + Impl 的胶水壳 | `Apps/` 目录下的应用 |
| **业务实现层** | 独立编译 Target，水平隔离 | `Packages/Feature/` (待创建) |
| **通信契约层** | Interface + ServiceRegistry + Router | `Packages/Core/ServiceRegistry` + `Packages/UI/Router` |
| **基础底座层** | 绝对单向铁律：永不感知业务 | `Packages/Core/` + `Packages/UI/` |

## 📦 引入模块

### Phase 1: ServiceRegistry (通信契约层) ✅ 已完成

新增 `Packages/Core/ServiceRegistry/` 模块，包含：
- `ServiceProtocol` - 服务协议标记
- `ServiceLifecycle` - 生命周期管理（singleton/userScoped/transient）
- `ServiceRegistry` - 服务注册表（线程安全）
- `ModuleAssembly` - 模块装配协议
- `AppAssembly` - 装配根（拓扑排序 + 启动自检）

**测试结果**：8/8 通过 ✅

### Phase 2: 拦截式 Router (四态模型) ✅ 已完成

增强 `Packages/UI/Router/` 模块，实现文章中的四态拦截模型：

```swift
/// 四态拦截结果
public enum InterceptorResult {
    case proceed                    // 继续执行
    case redirect(to: String)       // 重定向（灰度降级 → Web 兜底）
    case suspend((() -> Void) -> Void) // 挂起（登录门禁 → resume 续跳）
    case reject                     // 拒绝
}

/// 路由元数据
public struct RouteMetadata {
    public var requiresAuth: Bool = false
    public var requiredRole: String?
    public var featureFlag: String?
}
```

**内置拦截器**：
- `AuthInterceptor` - 登录门禁（suspend/resume 模式）
- `GrayReleaseInterceptor` - 灰度降级（redirect 模式）
- `PermissionInterceptor` - 权限检查
- `LoggingInterceptor` - 日志记录

**优先级常量**：
```swift
enum InterceptorPriority {
    static let authentication = 100
    static let permission = 200
    static let grayRelease = 300
    static let logging = 999
}
```

**测试结果**：UIKit 测试（需 iOS 模拟器运行）

```swift
/// 模块装配协议
public protocol ModuleAssembly {
    /// 模块名称
    static var name: String { get }
    
    /// 装配服务到 Registry
    static func assemble(services: ServiceRegistry)
    
    /// 模块依赖（可选）
    static var dependencies: [ModuleAssembly.Type] { get }
}

/// 装配根 - 应用启动时调用
public final class AppAssembly {
    public static func bootstrap(assemblies: [ModuleAssembly.Type]) {
        // 拓扑排序依赖
        // 依次调用 assemble
        // CI 启动自检
    }
}
```

### Phase 3: 拦截式 Router

增强现有 `Packages/UI/Router/`：

```swift
/// 路由拦截结果
public enum RouteInterceptResult {
    case proceed                    // 继续执行
    case redirect(to: URL)          // 重定向到其他路由
    case suspend(resume: () -> Void) // 挂起（如等待登录）
    case reject                     // 拒绝
}

/// 路由拦截器协议
public protocol RouteInterceptor {
    func intercept(url: URL, parameters: [String: String]) -> RouteInterceptResult
}

/// 拦截器优先级
public enum InterceptorPriority: Int {
    case authentication = 100   // 登录检查
    case permission = 200       // 权限检查
    case grayRelease = 300      // 灰度降级
    case logging = 999          // 日志记录
}
```

### Phase 4: 反模式检查 (CI 脚本)

```bash
#!/bin/bash
# scripts/check-component-anti-patterns.sh

# 1. 检查胖接口：Interface 层不应包含完整 Entity
# 2. 检查巨型 CommonKit：按变更频率拆分
# 3. 检查循环依赖：保证 DAG

echo "Checking component anti-patterns..."
# 实现检查逻辑
```

## 📋 实施计划

| 阶段 | 任务 | 状态 |
|------|------|------|
| Phase 1 | ServiceRegistry 核心实现 | ✅ 完成 |
| Phase 2 | ModuleAssembly 机制 | ✅ 完成（已集成到 Phase 1） |
| Phase 3 | 拦截式 Router 增强 | ✅ 完成（四态模型 + 内置拦截器） |
| Phase 4 | CI 反模式检查脚本 | ✅ 完成 |
| Phase 5 | 示例 Feature 模块 | ✅ 完成（UserFeature） |
| Phase 6 | 文档和最佳实践 | ✅ 完成 |

## 🚫 三大反模式（Code Review 卡死）

1. **胖接口**：把完整 Entity 塞进 Interface → 改一个字段全量重编
   - **解法**：只放最小 DTO 投影

2. **巨型 CommonKit**：万物往一个底层库扔 → 动一行全工程重编
   - **解法**：按变更频率纵向切薄

3. **Interface 循环依赖**：互相引用成环 → 编译报错
   - **解法**：抽 DomainPrimitives 保证 DAG

## 🔗 参考

- [iOS 组件化与跨模块解耦架构](https://mp.weixin.qq.com/s/Qymo3Lzz0x1SNUeE53FFA)
- CTMediator (casatwy)
- MGJRouter / JLRoutes
