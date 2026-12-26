# iOS App Factory 规划（TODO）

> 最后更新：2026-12-26
> 维护人：工程师

## 状态说明

- 🔄 进行中：正在开发
- ⏸️ 暂停：因依赖或优先级暂停
- ✅ 已完成：已合并到 master
- ❌ 已废弃：不再做（附原因）
- 📋 待开始：已规划未开始

## 页面方案矩阵

| 方案 | 定位 | 适用场景 | 状态 |
|------|------|----------|------|
| **FlexKit** | 动态化（JS/JSON 下发） | 挂件/卡片/简单页面/部分复杂页面 | ✅ 已完备 |
| **原生方案** | 纯原生高性能 | Chat/Feed/直播等极端性能场景 | 📋 设计中 |
| **React Native** | 跨平台动态化 | 复杂页面（后续引入） | 🔮 规划中 |

## 近期任务（1-2 周）

- 📋 **P1: 原生方案设计** — 调研 ComponentFlow/KwaiComponent，设计 Container + Component 架构
- 📋 **P3: FlexKit DSL 稳定化** — 对标 React JSX 语法，完善文档
- 📋 **C1-C2: 模板 CI 集成** — BankingApp/ShortVideoApp 编译验证 CI job

## 中期任务（1-2 月）

- 📋 **T1-T4: Telegram App 最小可用 IM** — Chat + Contacts 核心子集，验证框架能力
  - T1: 数据层（消息模型、本地存储 GRDB、网络层 Mock）
  - T2: 原生页面（Chat 列表 + Chat 详情页，用原生方案）
  - T3: Contacts（联系人列表 + 搜索）
  - T4: 联调（端到端跑通，性能测试）
- 📋 **P2: 原生方案 Demo 验证** — 实现 Demo 页面，验证性能
- 📋 **P4: React Native 评估** — 技术选型、集成方案、与 FlexKit 的关系

## 长期愿景

- 真正的 "App 工厂"：输入需求描述 → Agent 选择模板 + 组合模块 → 生成可运行 App
- 三套方案协同：FlexKit（动态化）+ 原生（高性能）+ RN（跨平台），按场景自动选择
- 多平台扩展：macOS / tvOS / watchOS 共享 Core/UI

## 暂停任务

（暂无）

## 已废弃任务

（暂无）

## 已完成任务

- ✅ **Phase 1-3（A-H）全部完成** — FlexKit 全链路（DSL → 编译 → 渲染 → HotReload）
- ✅ **Telegram 吸纳完成** — A1-A5, B1-B5, F1-F4, G1-G5, H1-H2
- ✅ **BankingApp / ShortVideoApp 模板落地** — 双方向验证（金融安全型 + 内容消费型）
- ✅ **AgentDebugKit (MCP)** — PR #3 已合并，运行时调试工具链
- ✅ **Factory MCP 架构查询工具** — PR #10 已合并
