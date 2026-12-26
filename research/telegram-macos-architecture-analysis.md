# Telegram macOS 架构深度分析 & ios-app-factory 迁移方案

> 研究日期：2026-12-26
> 来源：https://github.com/TelegramMessenger/telegram-macos

## 一、Telegram macOS 核心架构亮点

### 1.1 Loom 声明式 UI 引擎

**核心特点：**
- 自定义声明式 UI 语言（`.loom` 文件）
- 编译时验证，生成 `.loomb` 二进制产物
- **Live Reload**：修改 `.loom` 文件秒级生效，无需重新编译
- 信任模型：`untrusted < user < app` 三级权限控制

**架构流程：**
```
<area>.<screen>.loom ──LoomScreensPlugin (build time)──▶ .loomb (编译产物)
       │
       ▼
LoomScreens.make / LoomScreenRegistry ─▶ LoomScreenController ─▶ LoomView
       │
       ▼
LoomRuntime (state, sources, handlers) ─▶ LayoutEngine ─▶ Renderer ─▶ CALayers
```

**关键设计：**
- 屏幕逻辑写在 `.loom` 文档中：格式化、文本组装、排序、过滤、分组、可见性、验证
- Swift Host 只负责展示，不包含业务逻辑（`lint-hosts.py` 强制检查）
- 数据通过 `TelegramEngine` 读取，Loom 层不直接访问 Postbox

### 1.2 严格的分层架构（90+ packages）

```
┌─────────────────────────────────────────────────────────────┐
│ App Target (Telegram-Mac/)                                   │  ← 薄层，只负责装配
├─────────────────────────────────────────────────────────────┤
│ Screen Packages (*UI)                                        │  ← 每个功能一个包，互不依赖
├─────────────────────────────────────────────────────────────┤
│ Shared Feature Code (Models, Shared UI, XPC Clients)         │  ← 可复用的功能代码
├─────────────────────────────────────────────────────────────┤
│ Shared Feature Contracts (Hooks, Navigation)                 │  ← 跨功能通信契约
├─────────────────────────────────────────────────────────────┤
│ Hubs (TelegramContext, TelegramTheme, Localization...)       │  ← 核心枢纽，不依赖功能
├─────────────────────────────────────────────────────────────┤
│ Shared Core (TGUIKit, ColorPalette, SharedCore framework)    │  ← 共享基础设施
├─────────────────────────────────────────────────────────────┤
│ Foundation Helpers (FoundationUtils, Strings, DateUtils...)  │  ← 纯工具，无 UI
├─────────────────────────────────────────────────────────────┤
│ Engine (packages/Loom - LoomCore, LoomCompiler, LoomUI...)   │  ← 声明式 UI 引擎
├─────────────────────────────────────────────────────────────┤
│ Core (telegram-ios submodules: TelegramCore, Postbox...)     │  ← 只读，不修改
└─────────────────────────────────────────────────────────────┘
```

**核心规则：**
- 每层只能依赖下层
- **UI 包之间不互相依赖**（最重要的规则！）
- Hub 不包含功能代码，Hub 变更会重编大部分包
- 通过 Hooks 和 ID 导航实现跨功能通信

### 1.3 依赖规则强制工具

**lint-deps 工具：**
```bash
python3 -B tools/lint-deps              # 检查所有包的依赖规则
python3 -B tools/lint-deps --ci         # CI 模式，检查基线外的违规
python3 -B tools/lint-deps --fix-unused # 移除未使用的依赖声明
```

**规则示例：**
- `ui_to_ui`：UI 包不能依赖其他 UI 包
- 每个包只声明实际使用的模块
- 新依赖需要理由记录在 `tools/lint-deps.allow.json`

### 1.4 Hook 机制（松耦合跨模块通信）

**Hook 类型：**
- `FeatureNavigationHooks` - 类型化导航动作
- `FilePanelHooks` - 文件面板
- `HiddenChatHooks` - 隐藏聊天
- `PeerAvatarHooks` - 头像渲染
- `SceneEffectHooks` - 场景效果

**使用方式：**
```swift
// 定义 Hook（在共享契约包中）
public struct FeatureNavigationHooks {
    public static var openChat: ((ChatID) -> Void)?
    public static var openSettings: (() -> Void)?
}

// 安装 Hook（在 App Target 中）
FeatureNavigationHooks.openChat = { id in
    // 实际导航实现
}

// 使用 Hook（在功能包中）
FeatureNavigationHooks.openChat?(chatID)
```

### 1.5 XPC 安全隔离

**核心原则：**
- 不可信数据（图片、媒体、文档、Lottie、插件资源）只在 XPC 服务中解析
- 主进程只接收有界、验证后的结果

**XPC 服务示例：**
- `ImageDecodeXPC` - 图片解码
- `AudioDecodeXPC` - 音频解码
- `CodeHighlightXPC` - 代码高亮
- `DocumentXPC` - 文档处理

### 1.6 开发工具链

| 工具 | 功能 |
|------|------|
| `tgdocs` | 文档搜索（离线，0.1s 响应） |
| `loom` | Loom CLI（编译、预览、调试） |
| `screen-lab` | 屏幕性能基准测试 |
| `loom-bench` | Loom 引擎基准测试 |
| `component-lab` | 组件性能测试 |
| `perflab` | 性能实验室 |
| `tgdev` | 开发检查器（元素树、截图） |
| `l10n` | 字符串本地化生成 |
| `lint-deps` | 依赖规则检查 |
| `lint-hosts.py` | Host 代码检查 |

### 1.7 Live Reload 开发体验

**流程：**
1. 编辑 `.loom` 文件
2. Debug 应用实时重新渲染
3. 使用 `tools/tgdev/tgdev shot --window` 查看效果
4. 无需重新编译、重启应用

**关键：**
- 新英文字符串也能实时重载（`python3 -B tools/l10n gen`，2秒）
- Swift 变更需要重新编译，但在后台进行，Markup 继续迭代

### 1.8 性能优化规则

- 每帧一次 Core Animation commit
- commit 中不做 CPU 绘制
- 图片在主线程外解码
- 正常使用内存 < 100MB
- Release 包使用 `-Osize` 编译
- 热路径包使用 `-O` 编译

---

## 二、ios-app-factory 现状对比

### 当前架构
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

### 已有模块
- **Core**: Networking, Persistence, Logging, Keychain, Analytics, DI, CrashReporter, AppState, ResourceLoader, ReactiveKit, MessageBus, AOPKit, LaunchKit
- **UI**: DesignSystem, Components, ImageLoader, Router, LayoutKit, AnimationKit, RichTextKit
- **Debug**: DebugPanel, NetworkInspector, PerformanceMonitor
- **Templates**: BasicApp, TabBarApp, NavigationApp

### 差距分析

| 维度 | Telegram macOS | ios-app-factory | 差距 |
|------|----------------|-----------------|------|
| 模块化粒度 | 90+ 个功能包 | 4 个大包 | 需要细化拆分 |
| 依赖规则 | lint-deps 强制 | 无 | 需要引入工具 |
| 跨模块通信 | Hook 机制 | 直接依赖 | 需要引入 Hook |
| UI 开发 | Loom 声明式 + Live Reload | UIKit 直接开发 | 可借鉴思路 |
| 安全隔离 | XPC 服务 | 无 | iOS 可用 Extension |
| 工具链 | 完整（tgdocs, loom, labs） | 基础 | 需要建设 |
| 性能基准 | screen-lab, perflab | PerformanceMonitor | 需要增强 |

---

## 三、可迁移的核心能力

### 3.1 模块化架构增强（优先级：P0）

**目标：** 从 4 个大包拆分为 20+ 个功能包

**迁移方案：**

1. **拆分 UI 包**
   ```
   AppFactoryUI/
   ├── DesignSystem/          # 设计系统（颜色、字体、间距）
   ├── Components/            # 通用组件（按钮、卡片、Toast）
   ├── ImageLoader/           # 图片加载
   ├── Router/                # 路由系统
   ├── LayoutKit/             # 布局 DSL
   ├── AnimationKit/          # 动画库
   └── RichTextKit/           # 富文本
   ```

2. **拆分 Core 包**
   ```
   AppFactoryCore/
   ├── Networking/            # 网络请求
   ├── Persistence/           # 数据持久化
   ├── Logging/               # 日志系统
   ├── Keychain/              # 安全存储
   ├── Analytics/             # 数据埋点
   ├── DI/                    # 依赖注入
   ├── CrashReporter/         # 崩溃监控
   ├── AppState/              # 状态管理
   ├── ReactiveKit/           # 响应式编程
   └── MessageBus/            # 消息总线
   ```

3. **新增 Hook 包**
   ```
   AppFactoryHooks/
   ├── NavigationHooks/       # 导航钩子
   ├── ThemeHooks/            # 主题钩子
   ├── AnalyticsHooks/        # 埋点钩子
   └── FeatureFlags/          # 功能开关
   ```

### 3.2 依赖规则强制工具（优先级：P0）

**目标：** 引入 lint-deps 类似的工具，强制 UI 包不互相依赖

**迁移方案：**

创建 `scripts/lint-deps.py`：
```python
#!/usr/bin/env python3
"""
依赖规则检查工具
规则：
1. *UI 包不能依赖其他 *UI 包（除了 SharedComponents）
2. 每个包只声明实际使用的模块
3. Hub 包不依赖功能包
"""

import os
import re
import json
import sys
from pathlib import Path
from typing import Set, Dict, List

SHARED_COMPONENTS = {
    'DesignSystem', 'Components', 'ImageLoader',
    'AlertsUI', 'AvatarUI', 'InputView'
}

def parse_package_swift(path: Path) -> Set[str]:
    """解析 Package.swift 提取依赖"""
    content = path.read_text()
    deps = set()
    # 匹配 .product(name: "xxx", package: "yyy")
    for match in re.finditer(r'\.product\s*\(\s*name:\s*"([^"]+)"', content):
        deps.add(match.group(1))
    return deps

def check_ui_to_ui(packages: Dict[str, Set[str]]) -> List[str]:
    """检查 UI 包之间的依赖"""
    violations = []
    ui_packages = {p for p in packages if p.endswith('UI')}
    
    for pkg, deps in packages.items():
        if pkg.endswith('UI'):
            for dep in deps:
                if dep in ui_packages and dep not in SHARED_COMPONENTS and dep != pkg:
                    violations.append(f"{pkg} -> {dep} (ui_to_ui violation)")
    
    return violations

def main():
    packages_dir = Path('Packages')
    packages = {}
    
    for package_dir in packages_dir.iterdir():
        if package_dir.is_dir():
            package_swift = package_dir / 'Package.swift'
            if package_swift.exists():
                packages[package_dir.name] = parse_package_swift(package_swift)
    
    violations = check_ui_to_ui(packages)
    
    if violations:
        print("❌ Dependency violations found:")
        for v in violations:
            print(f"  - {v}")
        sys.exit(1)
    else:
        print("✅ All dependency rules passed")

if __name__ == '__main__':
    main()
```

### 3.3 Hook 机制（优先级：P1）

**目标：** 引入 Hook 机制实现松耦合跨模块通信

**迁移方案：**

创建 `Packages/AppFactoryHooks/Sources/NavigationHooks/NavigationHooks.swift`：
```swift
import Foundation

/// 导航钩子 - 解耦模块间的导航依赖
public struct NavigationHooks {
    /// 打开聊天界面
    public static var openChat: ((String) -> Void)?
    
    /// 打开设置页面
    public static var openSettings: (() -> Void)?
    
    /// 打开用户资料
    public static var openUserProfile: ((String) -> Void)?
    
    /// 返回上一页
    public static var goBack: (() -> Void)?
    
    /// 重置所有钩子（测试用）
    public static func reset() {
        openChat = nil
        openSettings = nil
        openUserProfile = nil
        goBack = nil
    }
}

/// 主题钩子 - 解耦主题相关依赖
public struct ThemeHooks {
    /// 获取主题颜色
    public static var getColor: ((String) -> Any?)?
    
    /// 获取主题字体
    public static var getFont: ((String) -> Any?)?
    
    /// 切换主题
    public static var switchTheme: ((String) -> Void)?
}

/// 埋点钩子 - 解耦埋点依赖
public struct AnalyticsHooks {
    /// 记录事件
    public static var trackEvent: ((String, [String: Any]?) -> Void)?
    
    /// 记录页面
    public static var trackPage: ((String, [String: Any]?) -> Void)?
}
```

**使用方式：**
```swift
// 在 App Target 中安装钩子
NavigationHooks.openChat = { chatId in
    let vc = ChatViewController(chatId: chatId)
    navigationController.pushViewController(vc, animated: true)
}

// 在功能模块中使用
func onChatButtonTapped() {
    NavigationHooks.openChat?(chatId)
}
```

### 3.4 声明式 UI 思路（优先级：P2）

**目标：** 借鉴 Loom 的声明式思路，但不直接搬引擎

**迁移方案：**

1. **SwiftUI 优先策略**
   - 新功能优先使用 SwiftUI
   - UIKit 组件通过 `UIViewRepresentable` 包装
   - 逐步迁移现有组件

2. **声明式 DSL（可选）**
   ```swift
   // 类似 Loom 的声明式语法
   Screen("settings") {
       Section("General") {
           ToggleRow("Dark Mode", isOn: $isDarkMode)
           NavigationRow("Language", value: currentLanguage)
       }
       Section("Account") {
           ButtonRow("Logout", style: .destructive) {
               logout()
           }
       }
   }
   ```

3. **Live Reload 工具（可选）**
   - 使用 InjectionIII 实现 Swift 代码热重载
   - 或使用 SwiftUI Preview 快速迭代

### 3.5 安全隔离模型（优先级：P2）

**目标：** 借鉴 XPC 安全隔离思路

**iOS 实现方案：**

1. **App Extension 隔离**
   - 图片解码放在 Share Extension 或 Today Widget
   - 主 App 只接收解码后的 UIImage

2. **Process 隔离（macOS Catalyst）**
   - 使用 XPC Service（macOS 部分）
   - 或使用 `NSTask` 启动子进程处理不可信数据

3. **Sandbox 隔离**
   - 使用 iOS Sandbox 机制
   - 不可信数据在独立目录处理
   - 验证后才移动到主目录

### 3.6 工具链建设（优先级：P1）

**目标：** 建设类似 Telegram 的开发工具链

**迁移方案：**

1. **文档搜索工具**
   ```bash
   # scripts/factory-docs
   #!/bin/bash
   # 搜索所有模块文档
   grep -r "$1" Packages/*/README.md Packages/*/docs/
   ```

2. **模块信息工具**
   ```bash
   # scripts/module-info
   #!/bin/bash
   # 显示模块依赖关系
   cat "Packages/$1/Package.swift" | grep -E '(dependencies|targets)'
   ```

3. **性能基准测试**
   ```swift
   // Packages/AppFactoryDebug/Sources/PerformanceLab
   public struct PerformanceLab {
       public static func benchScroll(name: String, iterations: Int = 100) {
           // 滚动性能测试
       }
       
       public static func benchRender(name: String, view: () -> UIView) {
           // 渲染性能测试
       }
   }
   ```

### 3.7 性能优化规则（优先级：P2）

**目标：** 引入 Telegram 的性能优化规则

**迁移方案：**

1. **内存限制**
   ```swift
   // 在 AppState 中监控
   public class MemoryMonitor {
       public static let limitMB = 100
       
       public static func check() {
           let used = ProcessInfo.processInfo.physicalMemory / 1024 / 1024
           if used > limitMB {
               Logger.warning("Memory usage exceeded limit: \(used)MB")
           }
       }
   }
   ```

2. **图片解码优化**
   ```swift
   // ImageLoader 中异步解码
   public func loadImage(url: URL, completion: @escaping (UIImage?) -> Void) {
       DispatchQueue.global(qos: .userInitiated).async {
           // 在后台线程解码
           let image = decodeImage(data: data)
           DispatchQueue.main.async {
               completion(image)
           }
       }
   }
   ```

3. **动画优化**
   ```swift
   // 使用 Core Animation 批量提交
   CATransaction.begin()
   CATransaction.setDisableActions(true)
   // 批量修改 layer 属性
   CATransaction.commit()
   ```

---

## 四、迁移路线图

### Phase 1: 基础架构增强（2-3 周）

- [ ] 拆分 UI 包为 7 个独立包
- [ ] 拆分 Core 包为 10 个独立包
- [ ] 创建 lint-deps.py 依赖检查工具
- [ ] 集成到 CI 流程

### Phase 2: Hook 机制引入（1-2 周）

- [ ] 创建 AppFactoryHooks 包
- [ ] 实现 NavigationHooks, ThemeHooks, AnalyticsHooks
- [ ] 在示例应用中演示使用方式
- [ ] 编写使用文档

### Phase 3: 工具链建设（2-3 周）

- [ ] 创建 factory-docs 文档搜索工具
- [ ] 创建 module-info 模块信息工具
- [ ] 创建 PerformanceLab 性能基准测试
- [ ] 集成到 Makefile

### Phase 4: 声明式 UI 探索（3-4 周）

- [ ] 评估 SwiftUI 迁移策略
- [ ] 创建 SwiftUI 版本的 DesignSystem
- [ ] 创建声明式 DSL 原型（可选）
- [ ] 集成 InjectionIII 热重载（可选）

### Phase 5: 安全隔离模型（2-3 周）

- [ ] 设计 iOS 安全隔离方案
- [ ] 实现图片解码隔离（App Extension）
- [ ] 实现不可信数据处理隔离
- [ ] 编写安全最佳实践文档

---

## 五、关键收获总结

### 5.1 架构层面

1. **模块化粒度决定可维护性**
   - 90+ 个包 vs 4 个大包
   - 细粒度模块更容易测试、复用、维护

2. **依赖规则必须强制**
   - 仅靠约定不够，需要工具强制
   - UI 包不互相依赖是关键规则

3. **Hook 机制实现松耦合**
   - 跨模块通信通过 Hook
   - 避免直接依赖，提高可测试性

### 5.2 开发体验层面

1. **Live Reload 提升效率**
   - 修改秒级生效
   - 减少编译等待时间

2. **完整工具链支撑**
   - 文档搜索、模块信息、性能测试
   - 工具让规范落地

### 5.3 性能层面

1. **内存限制意识**
   - 100MB 限制
   - 监控 + 告警

2. **主线程保护**
   - 图片解码异步
   - 动画批量提交

---

## 六、参考资料

- [Telegram macOS GitHub](https://github.com/TelegramMessenger/telegram-macos)
- [START_HERE.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/docs/START_HERE.md)
- [ARCHITECTURE.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/docs/ARCHITECTURE.md)
- [AGENTS.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/AGENTS.md)
- [Loom 引擎文档](https://github.com/TelegramMessenger/telegram-macos/tree/master/packages/Loom)

---

**结论：** Telegram macOS 的架构设计非常成熟，值得深入学习。建议优先迁移「模块化拆分 + 依赖规则强制 + Hook 机制」这三项，这是架构可维护性的基础。声明式 UI 和安全隔离可以后续逐步探索。
