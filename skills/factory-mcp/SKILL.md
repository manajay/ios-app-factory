---
name: factory-mcp
description: iOS App Factory 架构查询工具。提供模块依赖图、编码规范、功能放置建议，帮助 Agent 理解项目架构。
version: 1.0.0
tags: [architecture, query, agent-support]
---

# Factory MCP - 架构查询工具

> 让 Agent 理解 iOS App Factory 的项目架构，做出架构一致的决策。

## 前置条件

```bash
cd ~/Downloads/Projects/ios-app-factory
```

## 能力清单

### 1. 查询项目架构概览

**命令**：
```bash
python3 scripts/lint-deps.py --architecture
```

**输出**：
- 所有模块列表（Packages/ + Apps/）
- 模块依赖关系图
- 模块分类（Core/UI/Feature/App）

**使用场景**：
- 开始新功能前，了解项目结构
- 决定新功能放在哪个模块
- 理解模块间的依赖关系

### 2. 查询模块详情

**命令**：
```bash
python3 scripts/lint-deps.py --module <ModuleName>
```

**输出**：
- 模块的依赖列表
- 被哪些模块依赖
- 模块的职责描述（从 README 或代码注释提取）

**使用场景**：
- 深入了解某个模块
- 判断是否应该修改这个模块

### 3. 查询编码规范

**命令**：
```bash
cat docs/CODING_CONVENTIONS.md
```

**输出**：
- 命名规范
- 文件组织规范
- 依赖规则

**使用场景**：
- 写代码前了解规范
- 代码审查时检查规范

### 4. 建议功能放置位置

**命令**：
```bash
python3 scripts/lint-deps.py --suggest <feature-description>
```

**输出**：
- 建议的模块名称
- 理由（基于依赖规则和功能性质）

**使用场景**：
- 新功能开发前，决定放在哪里
- 避免违反模块化原则

**示例**：
```bash
python3 scripts/lint-deps.py --suggest "用户登录界面"
# 输出：
# 建议模块：AuthUI
# 理由：这是 UI 层功能，应该放在独立的 UI 模块，不依赖其他 UI 模块
```

### 5. 检查依赖违规

**命令**：
```bash
python3 scripts/lint-deps.py
```

**输出**：
- 循环依赖
- 未声明的依赖
- 未使用的依赖声明

**使用场景**：
- 代码提交前检查
- 定期架构健康检查

## 架构原则

### 核心规则

1. **模块间不互相依赖 UI 包**
   - UI 模块（*UI）只能被 App Target 依赖
   - UI 模块之间不能互相依赖

2. **依赖方向：上层依赖下层**
   ```
   App Target → Feature Packages → Shared Core → Foundation
   ```

3. **Hub 不包含功能代码**
   - Hub（如 AppContext）只负责装配，不包含业务逻辑
   - Hub 变更会导致大量模块重编

4. **通过 Hook 实现松耦合**
   - 跨模块通信用 Hook，不用直接依赖
   - Hook 定义在共享契约包中

### 模块分类

| 类型 | 命名规则 | 示例 | 说明 |
|------|----------|------|------|
| Foundation | *Utils, *Helpers | FoundationUtils | 纯工具，无 UI |
| Core | *Core, *Kit | TelegramCore | 核心业务逻辑 |
| Shared | Shared* | SharedUI | 跨功能共享 |
| Feature | *UI, *Feature | ChatUI | 具体功能 |
| Hub | *Context, *Hub | AppContext | 装配层 |
| App | App Target | Telegram | 最终产物 |

## 编码规范摘要

### 命名规范

- **模块名**：PascalCase，如 `ChatUI`
- **文件名**：PascalCase，如 `ChatViewController.swift`
- **类名**：PascalCase，如 `ChatViewModel`
- **方法名**：camelCase，如 `loadMessages()`
- **常量**：camelCase，如 `maxRetryCount`

### 文件组织

```
ModuleName/
├── Sources/
│   ├── Models/          # 数据模型
│   ├── ViewModels/      # 视图模型
│   ├── Views/           # UI 组件
│   ├── Services/        # 业务逻辑
│   └── Utils/           # 工具函数
├── Tests/
└── Package.swift
```

### 依赖声明

```swift
// Package.swift
dependencies: [
    .package(path: "../Core"),           // 内部依赖
    .package(url: "...", from: "1.0.0"), // 外部依赖
]
```

**规则**：
- 只声明实际使用的依赖
- 优先使用内部模块，避免重复造轮子
- 外部依赖需要评审

## 使用示例

### 场景 1：开始新功能

**需求**：添加"用户个人资料编辑"功能

**步骤**：
1. 查询架构：`python3 scripts/lint-deps.py --architecture`
2. 建议位置：`python3 scripts/lint-deps.py --suggest "用户个人资料编辑"`
3. 了解规范：`cat docs/CODING_CONVENTIONS.md`
4. 开发功能
5. 检查依赖：`python3 scripts/lint-deps.py`

### 场景 2：代码审查

**步骤**：
1. 检查依赖违规：`python3 scripts/lint-deps.py`
2. 查询模块详情：`python3 scripts/lint-deps.py --module <ModuleName>`
3. 对照规范检查代码

### 场景 3：架构决策

**问题**：这个功能应该放在哪个模块？

**步骤**：
1. 分析功能性质（UI？业务逻辑？工具？）
2. 查询建议：`python3 scripts/lint-deps.py --suggest <feature>`
3. 查看候选模块的依赖：`python3 scripts/lint-deps.py --module <Candidate>`
4. 做出决策

## 输入/输出

**输入**：
- 功能描述（自然语言）
- 模块名称

**输出**：
- 架构概览（模块列表、依赖图）
- 模块详情（依赖、被依赖）
- 功能放置建议
- 依赖违规报告

## 与其他技能的关联

- **requirement-analysis**：需求分析后，用 factory-mcp 决定功能放置
- **solution-design**：方案设计时，用 factory-mcp 了解架构约束
- **code-review**：代码审查时，用 factory-mcp 检查依赖规则

## 扩展计划

### 短期（1-2 周）

- [ ] 实现 `--architecture` 参数
- [ ] 实现 `--module` 参数
- [ ] 实现 `--suggest` 参数

### 中期（1 个月）

- [ ] 从代码注释提取模块职责描述
- [ ] 支持可视化依赖图（Graphviz DOT 格式）
- [ ] 支持查询模块的代码行数、复杂度

### 长期（2-3 个月）

- [ ] 智能建议：基于历史 commit 学习模块职责
- [ ] 架构演进追踪：记录架构变化历史
- [ ] 自动生成模块文档
