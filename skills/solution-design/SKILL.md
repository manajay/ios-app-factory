---
name: solution-design
description: 方案设计阶段。基于需求规格设计技术方案与架构，产出设计文档与架构图。
version: 1.0.0
tags: [lifecycle, design, architecture, gate]
---

# Solution Design 方案设计

> 全生命周期第二阶段：将需求规格转化为可实施的技术方案。
> 在全生命周期工作流中，本阶段承接 `requirement-analysis` 的输出，为 `implementation` 提供设计蓝图。

## 前置条件

```bash
cd ~/Downloads/Projects/agent-platform/ts-harness
```

## 具体步骤

### 0.5 社区调研

在开始设计前，先调研社区和行业的成熟方案：

1. **搜索 GitHub 头部项目**：
   - star 数 > 1000
   - 最近 6 个月有更新
   - 有清晰的文档和示例

2. **调研大厂公开方案**：
   - Apple 官方（WWDC、Sample Code）
   - Google（Android 官方、Material Design）
   - 字节、美团、阿里等国内大厂的技术博客

3. **查看最佳实践**：
   - WWDC Session
   - 技术博客（Ray Wenderlich、Kodeco、Medium）
   - 开源项目的 README 和实现

### 方案评估标准

评估候选方案时，使用以下优先级信号：

| 优先级 | 条件 | 说明 |
|--------|------|------|
| 🟢 高优 | star > 5000 + 大厂在用 + 最近活跃 | 直接采用 |
| 🟡 中优 | star > 1000 + 社区维护 | 评估后采用 |
| 🔴 低优 | star < 1000 或长期不更新 | 谨慎采用或自建 |

决策结果应该记录在 DECISIONS.md 中，包含：
- 调研的候选方案列表
- 每个方案的优缺点
- 最终选择及理由

### 1. 审阅需求文档

- 逐条确认需求项与验收标准
- 标记技术上有歧义或冲突的需求
- 确认非功能需求的量化指标

### 2. 识别技术约束与权衡

- 评估现有架构的扩展能力
- 列出可选技术方案并对比（至少 2 个候选）
- 记录权衡决策与理由（ADR 格式）

### 3. 设计系统架构

- 绘制组件交互图（模块/服务/数据流）
- 标注与 agent-platform 现有模块的集成点
- 确定新增的 capability 与 MCP 工具

### 4. 定义数据模型与 API 契约

- 核心数据结构的 TypeScript 类型定义
- API 接口定义（输入/输出/错误码）
- 与现有接口的一致性检查

### 5. 编写设计文档

使用 `templates/DESIGN-TEMPLATE.md` 编写，输出到 `docs/tasks/` 目录。

## 门禁条件

设计文档通过以下检查方可进入实现阶段：

- [ ] 所有需求项有对应的技术方案
- [ ] 架构决策有 ADR 记录
- [ ] 数据模型有 TypeScript 类型定义
- [ ] API 契约有输入/输出/错误码说明
- [ ] Tech Lead 评审通过
- [ ] 文档已归档到 `docs/tasks/`

## 输入/输出

**输入：**
- `SPEC-<feature>.md` — 需求规格文档（来自 `requirement-analysis`）
- 现有系统架构文档

**输出：**
- `DESIGN-<feature>.md` — 技术设计文档（格式见 `templates/DESIGN-TEMPLATE.md`）
- `ADR-<NNN>.md` — 架构决策记录（可选）
- 架构图（PNG/SVG/Mermaid）

## 与 agent-platform 的关联

在 agent-platform 项目中，方案设计需要考虑：
- 新增 capability 如何注册到能力系统（`agent-platform check`）
- MCP 工具服务器的扩展方式（`agent-platform-mcp`）
- 工作流模板是否需更新（`agent-platform-workflow`）

### 优先级信号

评估社区方案时：
- 🟢 高优：star > 5000 + 大厂在用 + 最近活跃
- 🟡 中优：star > 1000 + 社区维护
- 🔴 低优：star < 1000 或长期不更新
