# AGENTS.md — iOS App Factory Agent 入口指引

> 任何 AI Agent（工程师、worker）在本仓库动手前先读本文件。

## 动手前必读（按顺序）

1. **[TODO.md](./TODO.md)** — 当前规划与任务状态
   - 检查你要做的功能是否已在进行中/暂停/已完成
   - 避免重复开发
   - 如有冲突，终止并让用户确认

2. **[docs/INTROSPECTION.md](./docs/INTROSPECTION.md)** — 项目架构与决策记录
   - 了解页面方案矩阵（FlexKit/原生/RN）
   - 了解已决策的技术选型
   - 避免方向偏离

3. **[docs/workflows/](./docs/workflows/)** — 具体任务流程
   - 新增功能 → feature-dev.md
   - 修复 bug → bug-fix.md
   - 创建分支/合并 → git-branch-workflow.md

## 不可违反的红线

1. 禁止直接在 `master` 提交——所有改动走 `feat/`、`fix/`、`docs/` 任务分支
2. 新功能必须带单测；bug 修复必须带回归测试
3. 无评审记录（REVIEW.md）+ 负责人当次授权，不得合并
4. 完成凭据是 commit hash + build/test 输出，不是文字报告
5. iOS 端必须使用 UIKit，禁止 SwiftUI
6. 三端 UI 各自原生，禁止跨平台 UI 框架（Flutter/RN 等）——RN 仅用于后续跨平台动态化方案

## 冲突检测（动手前必查）

1. **读 TODO.md**：检查你要做的功能是否已在列表中
   - 如果状态是 🔄 进行中 → 联系负责人协调，不要重复开发
   - 如果状态是 ⏸️ 暂停 → 询问用户是否恢复，不要默默接手
   - 如果状态是 ❌ 已废弃 → 不要做，询问用户是否有新需求

2. **读 INTROSPECTION.md**：检查你的方案是否与已决策冲突
   - 如果冲突 → 终止任务，让用户确认（挂 needs-you）
   - 如果不确定 → 终止任务，让用户确认

3. **读 docs/research/**：检查相关调研是否已完成
   - 如果已有调研 → 基于调研结果继续，不要重复调研
   - 如果调研结论与你的方案冲突 → 让用户确认

## 页面方案矩阵

| 方案 | 定位 | 适用场景 | 状态 |
|------|------|----------|------|
| **FlexKit** | 动态化（JS/JSON 下发） | 挂件/卡片/简单页面/部分复杂页面 | ✅ 已完备 |
| **原生方案** | 纯原生高性能 | Chat/Feed/直播等极端性能场景 | 📋 设计中 |
| **React Native** | 跨平台动态化 | 复杂页面（后续引入） | 🔮 规划中 |

## 项目结构

| 目录 | 内容 |
|------|------|
| `Packages/Core/` | 20 个基础模块（Networking, Persistence, DI...） |
| `Packages/UI/` | 9 个 UI 模块（DesignSystem, Components, Router...） |
| `Packages/Debug/` | 5 个调试模块（DebugPanel, AgentDebugKit/MCP...） |
| `Packages/Media/` | 5 个媒体模块（VideoPlayer, VideoRecorder...） |
| `Packages/FlexKit/` | 8 个动态化模块（JS 运行时 + Bridge + 渲染器） |
| `Packages/Templates/` | 3 个项目脚手架 |
| `Apps/` | 示例 App（BankingApp, ShortVideoApp, FlexKitDemo） |
| `docs/` | 架构文档、调研产出、工作流规范 |
| `docs/research/` | 调研任务与产出 |

## 常用命令

```bash
# 构建所有模块
cd Packages && swift build

# 运行测试
cd Packages && swift test

# 构建示例 App
cd Apps/BankingApp && xcodegen && xcodebuild -workspace BankingApp.xcworkspace -scheme BankingApp build
```

## 角色与边界

| 事项 | 工程师 | Worker |
|------|--------|--------|
| 架构、技术选型、编码规范 | **主责** | 接受 spec，不自行决策 |
| 编码、测试 | 写 spec | **主责** |
| 规划、优先级 | **主责** | 按 spec 执行 |
