# iOS App Factory

> 模块化的 iOS 应用开发框架，通过 SPM 组件库 + 项目模板 + 运行时调试工具链，让 Agent 或开发者能一键生成不同形态的 iOS 应用。

## 快速开始

```bash
# 构建所有模块
cd Packages && swift build

# 创建新项目
cd Packages/Templates/Scripts
./create-project.sh MyApp basic

# 运行示例 App
cd Apps/BankingApp && xcodegen && open BankingApp.xcworkspace
```

## 模块概览

```
Packages/
├── Core/          # 20 个基础模块（Networking, Persistence, DI, ReactiveKit, MessageBus...）
├── UI/            # 9 个 UI 模块（DesignSystem, Components, Router, ImageLoader...）
├── Debug/         # 5 个调试模块（DebugPanel, AgentDebugKit/MCP, NetworkInspector...）
├── Media/         # 5 个媒体模块（VideoPlayer, VideoRecorder, BeautyFilter...）
├── FlexKit/       # 8 个动态化模块（JS 运行时 + Bridge + 渲染器 + HotReload）
├── Templates/     # 3 个项目脚手架（BasicApp / TabBarApp / NavigationApp）
└── flexkit-compiler/  # DSL → JSON IR 编译器（TypeScript）

Apps/
├── BankingApp/     # 银行 App 模板
├── ShortVideoApp/  # 短视频 App 模板
└── FlexKitDemo/    # FlexKit 演示 App
```

## 页面方案矩阵

| 方案 | 定位 | 适用场景 | 状态 |
|------|------|----------|------|
| **FlexKit** | 动态化（JS/JSON 下发） | 挂件/卡片/简单页面/部分复杂页面 | ✅ 已完备 |
| **原生方案** | 纯原生高性能 | Chat/Feed/直播等极端性能场景 | 📋 设计中 |
| **React Native** | 跨平台动态化 | 复杂页面（后续引入） | 🔮 规划中 |

## 技术栈

- **语言**：Swift 5.9+ / UIKit（不使用 SwiftUI）
- **包管理**：Swift Package Manager
- **构建**：XcodeGen + Makefile + fastlane
- **最低版本**：iOS 15.0+
- **核心依赖**：GRDB（持久化）、Kingfisher（图片）、JavaScriptCore（FlexKit 引擎）

## 文档导航

| 文档 | 用途 |
|------|------|
| [TODO.md](./TODO.md) | 当前规划与任务状态 |
| [AGENTS.md](./AGENTS.md) | Agent 工作手册（红线、工作流、冲突检测） |
| [docs/INTROSPECTION.md](./docs/INTROSPECTION.md) | 项目架构与决策记录 |
| [docs/architecture.md](./docs/architecture.md) | 架构设计详解 |
| [docs/COMPONENT_ARCHITECTURE.md](./docs/COMPONENT_ARCHITECTURE.md) | 组件化架构指南 |
| [docs/telegram-absorption-roadmap.md](./docs/telegram-absorption-roadmap.md) | Telegram 吸纳路线 |
| [docs/research/](./docs/research/) | 调研任务与产出 |

## 系统要求

- iOS 15.0+ / Swift 5.9+ / Xcode 15.0+ / macOS 12.0+

## 许可证

MIT License
