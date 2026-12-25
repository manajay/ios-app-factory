# Wikipedia iOS 架构研究

## 项目概览

| 维度 | 信息 |
|------|------|
| **GitHub** | wikimedia/wikipedia-ios |
| **Stars** | ~2k+ |
| **定位** | 维基百科官方 iOS 客户端 |
| **技术栈** | UIKit + Swift 6（严格并发）|

## 架构模式

**分层架构 + Coordinator**

- 严格分层：WMFData（数据层）永远不导入 UIKit
- WMFComponents（UI 层）不碰持久化
- Coordinator 模式桥接 UIKit 和 SwiftUI

## 模块结构

- **WMFData** — 数据层（纯 Swift，无 UIKit 依赖）
- **WMFComponents** — UI 组件层（SwiftUI + UIKit）
- **Wikipedia** — 主 App target
- 本地 Swift Packages，边界清晰
- `WMFDataMocks` — 测试用 Mock 库

## 核心技术选型

| 领域 | 选型 |
|------|------|
| **UI** | UIKit 为主 + 渐进 SwiftUI |
| **并发** | Swift 6 Concurrency（@MainActor + Actor）|
| **数据库** | Core Data |
| **响应式** | Combine + @Published |
| **依赖注入** | @ObservedObject 环境注入 |
| **设计系统** | WMFTheme（集中式 Token）|

## 关键设计亮点

### Swift 6 严格并发（生产环境）
- `@MainActor` ViewModel
- Actor 隔离数据控制器
- `Sendable` Models
- 编译期并发安全

### 分层严格
- WMFData 永远不导入 UIKit
- WMFComponents 不碰持久化
- 清晰的职责边界

### 设计系统 Token 化
- 集中式 Token（Color / Font / Icon / Spacing）
- `WMFTheme` — 一个地方查看每一个 icon/color/font
- 语义颜色 Token（`appEnvironment.theme.text`）

### 务实的 SwiftUI 迁移
- 只有新功能使用 SwiftUI
- Article reader、editor、复杂流程保留 UIKit
- Navigation bar 使用 `UIAppearance` API 保持一致性
- Coordinator 桥接两个世界

### 测试策略
- Mock 服务/Store 通过环境注入
- 临时目录中的真实 Core Data（集成测试）
- 每个模型版本都有迁移测试

### 环境注入模式
- `WMFAppEnvironment.current` — 所有 SwiftUI 视图通过 @ObservedObject 访问
- `WMFDataEnvironment` — 数据层环境

## 对 App 工厂的启发

| 可复用思路 | 应用场景 |
|-----------|---------|
| Swift 6 严格并发模型 | 编译期并发安全 |
| 分层严格（数据层无 UIKit）| 模块边界清晰 |
| 设计系统 Token 化 | 统一视觉规范 |
| Coordinator 桥接 UIKit/SwiftUI | 渐进式技术迁移 |
| 环境注入模式 | 依赖管理 |
| 每版本迁移测试 | 数据模型演进 |

## 深入研究

关键文件：
- `.github/copilot-instructions.md`（架构文档）
- `WMFComponents/Sources/WMFComponents/Style/WMFTheme.swift`（设计 Token）
- `WMFComponents/Sources/WMFComponents/Base/WMFComponentHostingController.swift