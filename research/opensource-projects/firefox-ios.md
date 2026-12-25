# Firefox iOS 架构研究

## 项目概览

| 维度 | 信息 |
|------|------|
| **GitHub** | mozilla-mobile/firefox-ios |
| **Stars** | ~12k |
| **定位** | Firefox 浏览器 iOS 版 |
| **技术栈** | UIKit + Swift + Rust 桥接 |

## 架构模式

**Coordinator + Redux 混合**

- 唯一公开记录 Redux on iOS 的大型 App Store 应用
- 导航作为状态的一部分（Coordinator + Redux 结合）
- 16 篇 ADR（架构决策记录）强制记录技术决策

## 模块结构

- **Client** — 主 App target
- **BrowserKit** — 独立 SPM 包，模块化拆分
- **Shared Kit** — 共享组件
- **Rust Bridge** — Mozilla Application Services 桥接
- 单仓库（Monorepo）托管两个 App + 共享 Kit + Rust 桥接

Kit 模块：BrowserKit, OnboardingKit, VPNKit 等

## 核心技术选型

| 领域 | 选型 |
|------|------|
| **UI** | UIKit |
| **状态管理** | Redux（单一状态树）|
| **网络** | Rust Application Services |
| **存储** | SQL + Rust 后端，协议抽象（`Profile`）|
| **并发** | GCD + Combine |
| **CI/CD** | Bitrise + Taskcluster |

## 关键设计亮点

### Redux on iOS（大规模验证）
- `AppState.swift` — 全局状态
- 唯一公开记录此方案的大型应用
- ADR 解释为什么选择 Redux

### BrowserKit SPM 分解
- 大应用拆分为独立可构建、可测试模块的蓝图
- API 边界强制：App target 消费模块，而非互相访问内部

### Rust/Swift 互操作
- Mozilla Application Services 桥接模板
- `RustSyncManagerAPI.swift` — 同步管理

### ADR 驱动文化
- 16 篇 ADR，每个技术决策都有书面记录
- 新贡献者可以理解决策理由
- 可移植到任何 >5 人的团队

### Feature Flag + Experiment 分离
- `Nimbus` 实验系统
- 分支可以早合并、晚发布
- 解耦部署、发布、学习周期

### 协议导向存储（Profile）
- `Providers/Profile.swift`
- 抽象多后端持久化（SQL + Rust + Remote）

### Coordinator + Redux 混合
- 导航作为状态的一部分
- `BaseCoordinator.swift` — 基础协调器

## 对 App 工厂的启发

| 可复用思路 | 应用场景 |
|-----------|---------|
| SPM 模块化拆分 | App 工厂的模块隔离 |
| ADR 架构决策记录 | 团队技术决策可追溯 |
| Redux 单一状态树 | 复杂状态管理场景 |
| Feature Flag + Experiment 分离 | 灰度发布、A/B 测试 |
| 协议导向存储抽象 | 多数据源统一管理 |

## 深入研究

关键文件：
- `Client/Redux/GlobalState/AppState.swift`
- `Client/TabManagement/TabManagerImplementation.swift`
- `Client/Coordinators/BaseCoordinator.swift`
- `Providers/Profile.swift`
- `BrowserKit/Package.swift`
-