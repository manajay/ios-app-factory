# iOS 大型开源应用架构横向对比

## 对比范围

- Signal iOS — 端到端加密通信
- Firefox iOS — 浏览器
- Wikipedia iOS — 百科全书客户端

（Telegram iOS 在另一个任务中单独研究）

## 一、架构模式总览

| 维度 | Signal iOS | Firefox iOS | Wikipedia iOS |
|------|-----------|-------------|---------------|
| **架构模式** | 协议导向 DI + Service Layer | Coordinator + Redux 混合 | 分层架构 + Coordinator |
| **UI 框架** | UIKit | UIKit | UIKit 为主 + 渐进 SwiftUI |
| **语言** | Swift + ObjC 混合 | Swift + Rust 桥接 | Swift（Swift 6 严格并发）|
| **模块化** | 内部模块 | BrowserKit 独立 SPM | WMFData / WMFComponents 本地包 |

## 二、核心技术选型

| 领域 | Signal | Firefox | Wikipedia |
|------|--------|---------|-----------|
| **网络** | 自研 NetworkManager + 审查规避 | Rust Application Services | URLSession 封装 |
| **数据库** | 加密 SQLite（GRDB） | SQL + Rust 后端 | Core Data |
| **并发** | GCD + Actor + TaskQueue 混合 | GCD + Combine | Swift 6 (@MainActor + Actor) |
| **响应式** | PromiseKit → async/await | Redux 单一状态树 | Combine + @Published |
| **依赖注入** | 协议注入 + 环境单例（渐进迁移）| 协议注入 + Redux Store | @ObservedObject 环境注入 |

## 三、各自最亮眼的设计

### Signal iOS — 安全至上
- 加密 DB + 加密附件存储，端到端安全
- `AppReadiness` 启动生命周期管理，延迟加载避免启动卡顿
- 协议边界清晰：`NetworkManagerProtocol`, `OWSURLSessionProtocol`
- NSE 复用核心消息/数据库 machinery
- 持久工作队列 + 事务性重试机制

### Firefox iOS — 工程化标杆
- Redux on iOS — 大型 App Store 应用中唯一公开记录的
- BrowserKit SPM 分解 — 大应用模块化拆分蓝图
- Rust/Swift 互操作 — 原生库桥接模板
- ADR（架构决策记录）— 16 篇，每个决策都有书面记录
- Feature Flag + Experiment 分离 — 解耦部署、发布、学习

### Wikipedia iOS — 现代 Swift 典范
- Swift 6 严格并发 — 生产环境 `@MainActor` ViewModel + Actor 隔离
- 分层严格 — WMFData 永远不导入 UIKit
- 设计系统 Token 化 — 集中式 WMFTheme
- 务实迁移 — Coordinator 桥接 UIKit/SwiftUI

## 四、对 App 工厂的启发

| 可复用思路 | 来源 | 应用场景 |
|-----------|------|---------|
| 协议导向 Service 边界 | Signal | 网络层、存储层抽象 |
| 启动生命周期管理（延迟加载）| Signal | App 启动性能优化 |
| 持久工作队列 + 事务重试 | Signal | 离线任务、消息发送 |
| SPM 模块化拆分 | Firefox | App 工厂的模块隔离 |
| ADR 架构决策记录 | Firefox | 团队技术决策可追溯 |
| Redux 单一状态树 | Firefox | 复杂状态管理场景 || Feature Flag + Experiment 分离 | Firefox | 灰度发布、A/B 测试 |
| Swift 6 严格并发模型 | Wikipedia | 编译期并发安全 |
| 设计系统 Token 化 | Wikipedia | 统一视觉规范 |
| Coordinator 桥接 UIKit/SwiftUI | Wikipedia | 渐进式技术迁移 |

## 五、推荐研究顺序

1. **Signal iOS** → 学习协议导向设计、启动优化、工作队列
2. **Firefox iOS** → 学习 SPM 模块化、Redux 状态管理、ADR 文化
3. **Wikipedia iOS** → 学习 Swift 6 并发、分层架构、设计系统
