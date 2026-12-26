# iOS App Factory 自省文档

> 最后更新：2026-12-26
> 更新人：工程师

## 文档导航

| 文档 | 用途 |
|------|------|
| [TODO.md](../TODO.md) | 当前规划与任务状态（动手前必查） |
| [AGENTS.md](../AGENTS.md) | Agent 工作手册（红线、工作流、冲突检测） |
| [docs/research/](./research/) | 调研任务与产出 |

## 1. 项目定位

- **一句话描述**：模块化的 iOS 应用开发框架（"App 工厂"），通过 SPM 组件库 + 项目模板 + 运行时调试工具链，让 Agent 或开发者能一键生成不同形态的 iOS 应用（银行类、短视频类、IM 类等）。
- **目标用户**：
  - 洁哥本人（快速原型、Agent 驱动开发）
  - 其他 iOS 开发者（通过模板复用基础设施）
  - AI Agent（通过 FlexKit / MCP 在运行时读写 App 代码与数据）
- **核心竞争力**：
  1. **双方向覆盖**：底层能力可覆盖"金融安全型（银行）"和"内容消费型（抖音）"两种极端 App 形态
  2. **Telegram 式自建栈**：借鉴 Telegram iOS 的 Library + App Shells 分层，不依赖第三方重型框架
  3. **Agent 原生**：FlexKit 提供 JS 运行时 + Bridge + Hot Reload + AgentIDE，让 Agent 能直接驱动 App

## 2. 架构全景

### 技术栈
- **语言**：Swift 5.9+ / UIKit（明确不使用 SwiftUI）
- **包管理**：Swift Package Manager（每模块独立 Package）
- **构建**：XcodeGen（project.yml）+ Makefile + fastlane + .gitlab-ci.yml
- **最低版本**：iOS 15.0+
- **核心三方依赖**：GRDB（持久化）、Kingfisher（图片）、JavaScriptCore（FlexKit 引擎）

### 模块划分

```
Packages/
├── Core/          # 20 个基础模块（Networking, Persistence, DI, ReactiveKit,
│                  #   MessageBus, AOPKit, LaunchKit, ServiceRegistry,
│                  #   SecurityKit, WebSocketKit, StateMachine, Localization...）
├── UI/            # DesignSystem, Components, Router, ImageLoader,
│                  #   LayoutKit, AnimationKit, RichTextKit, ListView, SwipeKit
├── Debug/         # DebugPanel, NetworkInspector, PerformanceMonitor,
│                  #   ViewHierarchy3D, AgentDebugKit (MCP 运行时调试)
├── Media/         # VideoPlayer, VideoRecorder, VideoPreloader,
│                  #   BeautyFilter, ShareKit, ColorManagement
├── Feature/       # 业务模块示例（UserFeature）
├── FlexKit/       # JS 运行时 + Bridge + Renderer + HotReload + AgentIDE
│                  #   （8 个子模块：FlexRuntime, FlexBridge, FlexRenderer,
│                  #    PreviewEngine, HotReload, CodeWorkspace,
│                  #    AgentRuntime, AgentIntegration）
├── Templates/     # BasicApp / TabBarApp / NavigationApp 脚手架
├── flexkit-compiler/        # DSL → JSON IR 编译器（TS）
└── flexkit-preact-renderer/ # Preact 端渲染器

Apps/
├── Telegram/       # Telegram 风格 IM App（长期目标）
├── BankingApp/     # 银行 App 模板（H1 ✅）
├── ShortVideoApp/  # 短视频 App 模板（H2 ✅）
└── FlexKitDemo/    # FlexKit 演示 App
```

### 关键设计决策
1. **UIKit 为基准，不用 SwiftUI** — 借鉴 Telegram，追求可控性与性能
2. **SPM 模块化** — 每模块独立 Package，编译隔离、增量编译友好
3. **Protocol-Service 强类型 + URL Router 弱类型** 双通道通信
4. **FlexKit 选型**：JavaScriptCore（系统自带、零依赖）+ Preact 渲染器双轨；Phase 3 引入编译器把 DSL 编译成 JSON IR，原生/Preact 都能渲染
5. **Telegram 吸纳策略**：精简版优先（Combine 替代自建 Signal、GRDB ValueObservation 替代 Postbox 全套），避免过度工程化

### 架构图（ASCII）

```
┌─────────────────────────────────────────────────────────────┐
│                    Apps/ (宿主应用)                          │
│   Telegram / BankingApp / ShortVideoApp / FlexKitDemo       │
├─────────────────────────────────────────────────────────────┤
│                    FlexKit (Agent 运行时)                    │
│   FlexRuntime · FlexBridge · FlexRenderer · HotReload       │
│   AgentRuntime · AgentIntegration · CodeWorkspace           │
├─────────────────────────────────────────────────────────────┤
│  Feature/     │  Media/          │  Debug/                  │
│  UserFeature  │  VideoPlayer     │  DebugPanel              │
│               │  VideoRecorder   │  AgentDebugKit (MCP)     │
│               │  BeautyFilter    │  NetworkInspector        │
│               │  ShareKit        │  PerformanceMonitor      │
├─────────────────────────────────────────────────────────────┤
│                    UI Layer                                  │
│   DesignSystem · Components · Router · ImageLoader          │
│   LayoutKit · AnimationKit · RichTextKit · ListView         │
│   SwipeKit · Theme (runtime switching)                      │
├─────────────────────────────────────────────────────────────┤
│                    Core Layer                                │
│   Networking · Persistence(GRDB) · DI · ReactiveKit         │
│   MessageBus · AOPKit · LaunchKit · ServiceRegistry         │
│   SecurityKit · WebSocketKit · StateMachine · Keychain      │
│   Localization · AppState · CrashReporter · Logging         │
├─────────────────────────────────────────────────────────────┤
│                    Templates + Compiler                      │
│   BasicApp · TabBarApp · NavigationApp                      │
│   flexkit-compiler (DSL → JSON IR)                          │
└─────────────────────────────────────────────────────────────┘
```

## 3. 功能地图

### 已实现功能

| 模块 | 能力 |
|------|------|
| **Core (20)** | Networking, Persistence (GRDB), DI, ReactiveKit (Combine 桥接), MessageBus, AOPKit, LaunchKit, ServiceRegistry, SecurityKit (SSL Pinning/越狱检测/国密), WebSocketKit, StateMachine, Keychain, Localization, AppState, CrashReporter, Logging, Analytics, ResourceLoader, FileSystem, Permission |
| **UI (9)** | DesignSystem, Components, Router (四态拦截), ImageLoader, LayoutKit, AnimationKit, RichTextKit, ListView (diff + 弹簧物理), SwipeKit |
| **Debug (5+)** | DebugPanel, NetworkInspector, PerformanceMonitor, ViewHierarchy3D, AgentDebugKit (MCP) |
| **Media (5)** | VideoPlayer, VideoRecorder, VideoPreloader, BeautyFilter, ShareKit |
| **FlexKit (8)** | FlexRuntime (JSC), FlexBridge (DB/Network/FS/Notify/Storage), FlexRenderer, PreviewEngine, HotReload, CodeWorkspace, AgentRuntime, AgentIntegration |
| **Telegram 吸纳** | A1-A5 全部 ✅, B1-B5 全部 ✅, F1-F4 ✅, G1-G5 ✅, H1-H2 ✅ |
| **Templates** | BasicApp / TabBarApp / NavigationApp + BankingApp + ShortVideoApp |

### 规划中功能
- **FlexKit Phase 3 已落地**：3A 编译器 + JSON IR、3B JSON 解释器 + 原生/Preact 双渲染器、3C Hot Reload + Agent 集成
- **Telegram App**：Apps/Telegram/ 目录已存在，但核心 IM 业务模块（Chat/Contacts/Settings）尚未实现
- **Phase F/G/H 已完成**：安全能力、媒体能力、两套 App 模板全部落地

### 功能重叠检查点
- **ReactiveKit vs Combine**：ReactiveKit 已简化为 Combine 的轻量封装（Observable + 桥接），不再自建 Signal/Promise，无重叠
- **DI vs ServiceRegistry**：DI 是运行时容器，ServiceRegistry 是编译期 Protocol-Service 装配，职责正交
- **Router vs URL Router**：UI/Router 是唯一的 URL 路由系统，无重叠
- **FlexKit Renderer vs UI Components**：FlexKit 渲染 JSON IR 生成的 UI 最终走 UIKit，与 UI/Components 是上层消费者关系，不重叠

## 4. 路线图与迭代方向

### 当前阶段
**FlexKit 集成收尾 + Telegram 吸纳完成**。Phase 1-3（A-H）全部完成，项目处于"基础设施完备、等待真实 App 业务填充"阶段。

### 页面方案矩阵（2026-12-26 洁哥确认）

| 方案 | 定位 | 适用场景 | 状态 |
|------|------|----------|------|
| **FlexKit** | 动态化（JS/JSON 下发） | 挂件/卡片/简单页面/部分复杂页面 | ✅ 已完备 |
| **原生方案（新增）** | 纯原生高性能 | Chat/Feed/直播等极端性能场景 | 📋 待设计 |
| **React Native** | 跨平台动态化 | 复杂页面（后续引入） | 🔮 规划中 |

原生方案核心诉求：纯原生性能 + 组件化架构，对标 KwaiComponent / ComponentFlow 思路。用于动态化方案性能不够的极端场景。

### 近期目标
1. **FlexKit 实战验证**：用 FlexKitDemo App 跑通 DSL → 编译 → 渲染 → Hot Reload 全链路
2. **AgentDebugKit 深化**：MCP 工具与 Hermes Agent 工作流打通
3. **Factory MCP 架构查询工具**：刚合并的 PR #10，让 Agent 能查询项目架构
4. **原生复杂页面方案设计**：调研 ComponentFlow / KwaiComponent，设计 Container + Component 机制

### 中期目标
1. **Telegram 风格 IM App 落地**：基于原生方案实现 Chat/Contacts（高性能场景验证）
2. **BankingApp / ShortVideoApp 业务化**：从模板升级为可演示的完整 App
3. **FlexKit DSL 稳定化**：基于实战反馈迭代 DSL 语法
4. **React Native 引入评估**：技术选型、集成方案、与 FlexKit 的关系

### 长期愿景
1. **真正的 "App 工厂"**：输入需求描述 → Agent 选择模板 + 组合模块 → 生成可运行 App
2. **多平台扩展**：macOS / tvOS / watchOS 共享 Core/UI
3. **组件文档站 + 代码生成工具**
4. **三套页面方案协同**：FlexKit（动态化）+ 原生（高性能）+ RN（跨平台），按场景自动选择

## 5. 技术债务与风险

### 高优先级
- **FlexKit 三阶段合并后缺少集成测试**：Phase 3A/3B/3C 分别有单元测试，但端到端（DSL → 编译 → 渲染 → HotReload）缺完整集成测试
- **Apps/Telegram 目录是空壳**：project.yml 和 Resources 存在，但 Sources 中业务模块未实现，容易让新人误以为已落地

### 中优先级
- **FlexKit 编译器是 TypeScript 实现**：与主仓库 Swift 栈割裂，构建链需要 Node.js 环境
- **SecurityKit 国密算法未经验证**：SM2/SM3/SM4 实现需要与官方测试向量对拍
- **BankingApp / ShortVideoApp 模板与 Packages 的依赖版本同步**：模板是快照，Packages 升级后模板可能滞后

### 低优先级
- **README 中的开发计划未更新**：仍停留在 Phase 13，未反映 FlexKit 和 Telegram 吸纳成果
- **Bazel 评估结论需定期复核**：当前 62 targets / 23K LOC 远低于阈值，但随 FlexKit/Telegram 增长可能触发

### 已知风险
1. **JavaScriptCore 性能上限**：FlexKit 重度 JS 调用可能遇到 JSC 瓶颈，需监控
2. **UIKit-only 策略的人才池限制**：拒绝 SwiftUI 可能影响外部贡献者
3. **Agent 驱动开发的调试复杂度**：FlexKit + HotReload + MCP 叠加后，问题定位链路变长

## 6. 已决策问题（2026-12-26 洁哥确认）

### ✅ 决策 1：FlexKit DSL 对标 React JSX
- **决策**：DSL 语法对标 React JSX，生态稳定，类似 React Native
- **补充**：高性能场景需要另一套方案（ComponentFlow 或原生）
- **后续行动**：调研 Telegram ComponentFlow 的能力边界，确定哪些页面用 FlexKit（动态下发），哪些用 ComponentFlow（高性能）

### ✅ 决策 2：Telegram App 选最小可用 IM
- **决策**：先做核心 IM 子集（Chat + Contacts）作为旗舰演示 App，验证框架能力后再扩展
- **范围**：不包含 Calls/Stickers/MTProto/E2E 加密等重型模块
- **预计时间**：1-2 个月

### ✅ 决策 3：FlexKit 编译器保持现状（TypeScript）
- **决策**：编译器是构建期工具，不进入 App，保持 TS 实现
- **澄清**：编译器把 DSL 转成 JSON IR，App 运行时只消费 JSON IR，不关心 DSL 语法
- **动态下发能力**：已满足。下发的是 JSON IR 或 JS bundle，App 内 FlexRuntime + FlexRenderer 渲染
- **高性能优化**：如未来遇到性能瓶颈，可考虑用 Rust/Go 重写渲染器（FFI 桥接），但不是当前重点

### ✅ 决策 4：模板采用活模板策略
- **决策**：BankingApp / ShortVideoApp 是活模板，持续跟随 Packages 升级
- **后续行动**：加 CI job 验证模板可编译，避免腐化

## 7. 待澄清问题

（暂无，所有问题已决策）

## 8. 变更日志

- 2026-12-26：初始版本（工程师基于 README / architecture.md / COMPONENT_ARCHITECTURE.md / app-directions-research.md / telegram-absorption-roadmap.md / git log / FlexKit specs 分析生成）
