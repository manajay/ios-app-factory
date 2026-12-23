---
name: requirement-analysis
description: 需求分析阶段。收集利益相关方输入，定义功能与非功能需求，产出需求规格文档与验收标准。
version: 1.0.0
tags: [lifecycle, requirement, analysis, gate]
---

# Requirement Analysis 需求分析

> 全生命周期第一阶段：将业务意图转化为可验证的需求规格文档。
> 配合 `agent-platform workflow generate --template full-lifecycle` 使用时，本阶段作为工作流的首个 stage。

## 前置条件

```bash
cd ~/Downloads/Projects/agent-platform/ts-harness
```

## 具体步骤

### 1. 收集利益相关方输入

- 与产品/业务方对齐核心诉求
- 明确目标用户群体与使用场景
- 收集现有系统约束与历史遗留问题

### 2. 识别功能与非功能需求

- 功能需求：系统应具备的能力（capability）
- 非功能需求：性能、安全、兼容性、可维护性指标
- 为 agent-platform 项目标注涉及的 capability 模块

### 2.5 深度思考（Agent 自运行）

在收集需求后，Agent 应先进行多轮自我对话，从以下维度分析需求：

- **通用性判断**：这个需求是通用的（多个项目会复用）还是定制的（只属于某个项目）？
- **架构契合度**：这个需求符合现有架构吗？还是需要重新设计？
- **可扩展性**：今天只做基础版，哪些扩展点需要预留？
- **依赖分析**：这个需求依赖什么模块？会被什么模块依赖？
- **边界分析**：输入输出的边界在哪？错误情况怎么处理？
- **维护成本**：这个需求的长期维护成本如何？是否会导致技术债务？

思考结果应该记录在 SPEC.md 的"设计考量"章节，供后续评审参考。


### 2.6 AppFactory 判断标准

在分析需求时，需要判断：
- 是否至少 2 个 App 会复用？→ 进 AppFactory
- 是否只属于某个 App？→ 不进 AppFactory
- 是否可扩展？→ 预留扩展点

### 3. 定义验收标准

每个需求项必须有可量化或可演示的验收条件：

```
需求 ID: REQ-001
描述: 支持通过协议定义图片加载接口
验收标准:
  - 能够加载 URL 图片并显示
  - 支持 placeholder 和 error 图片
  - 支持取消加载任务
  - 支持内存/磁盘缓存
```

### 4. 编写需求规格文档

使用 `templates/SPEC-TEMPLATE.md` 编写，输出到 `docs/tasks/` 目录。

### 5. 评审与确认

- 组织需求评审会议
- 记录评审意见与修改记录
- 获得利益相关方签字确认

## 门禁条件

需求文档通过以下检查方可进入下一阶段：

- [ ] 所有需求项有唯一 ID
- [ ] 每个需求有明确验收标准
- [ ] 非功能需求有量化指标
- [ ] 利益相关方评审通过
- [ ] 文档已归档到 `docs/tasks/`

## 输入/输出

**输入：**
- 业务需求描述（自然语言或会议纪要）
- 现有系统约束说明

**输出：**
- `SPEC-<feature>.md` — 需求规格文档（格式见 `templates/SPEC-TEMPLATE.md`）
- `acceptance-criteria.md` — 验收标准清单

## 与 agent-platform 的关联

在 agent-platform 项目中，需求分析的输出直接影响：
- `agent-platform workflow generate` 的 `--template` 选择
- `agent-platform check <capability>` 的依赖分析范围
- 后续 `solution-design` 阶段的架构决策
