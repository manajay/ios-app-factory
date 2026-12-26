# iOS 功能开发工作流

> 由 agent-platform 为项目 `iOS App Factory` 生成
> 每次接收新需求时，按以下流程执行。

**ID:** `feature-development-ios`
**平台:** ios
**生成日期:** 2026-12-23

---

## 流程总览

```
Phase 1: 需求分析 → Phase 2: 方案设计 → Phase 3: iOS 研发实现 → Phase 4: iOS 测试验证 → Phase 5: 代码评审 → Phase 6: 集成发布
    收集利益相关方输入       社区调研            准备开发环境          执行              查看变更范围          预部署检查           
```

**状态机**:
```
DRAFT → PHASE_1 → PHASE_2 → PHASE_3 → PHASE_4 → PHASE_5 → PHASE_6 → DONE
                                    ↑                      │
                                    └──── 驳回 ────────────┘
```

---

## Phase 1: 需求分析

**ID:** `requirement-analysis`
**版本:** 1.0.0
**来源:** `./skills/requirement-analysis/SKILL.md` (项目定制)

### 输入/输出

- **Inputs:** 业务需求
- **Inputs:** 系统约束
- **Outputs:** SPEC.md
- **Outputs:** acceptance-criteria.md

### 执行步骤

### 1. 收集利益相关方输入

- 与产品/业务方对齐核心诉求
- 明确目标用户群体与使用场景
- 收集现有系统约束与历史遗留问题

### 2. 识别功能与非功能需求

- 功能需求：系统应具备的能力（capability）
- 非功能需求：性能、安全、兼容性、可维护性指标
- 为 agent-platform 项目标注涉及的 capability 模块

### 2.5 深度思考（Agent 自运行）

- **通用性判断**：这个需求是通用的（多个项目会复用）还是定制的（只属于某个项目）？
- **架构契合度**：这个需求符合现有架构吗？还是需要重新设计？
- **可扩展性**：今天只做基础版，哪些扩展点需要预留？
- **依赖分析**：这个需求依赖什么模块？会被什么模块依赖？
- **边界分析**：输入输出的边界在哪？错误情况怎么处理？
- **维护成本**：这个需求的长期维护成本如何？是否会导致技术债务？

### 2.6 AppFactory 判断标准

- 是否至少 2 个 App 会复用？→ 进 AppFactory
- 是否只属于某个 App？→ 不进 AppFactory
- 是否可扩展？→ 预留扩展点

### 3. 定义验收标准

```
需求 ID: REQ-001
描述: 支持通过协议定义图片加载接口
验收标准:
  - 能够加载 URL 图片并显示
  - 支持 placeholder 和 error 图片
  - 支持取消加载任务
  - 支持内存/磁盘缓存
```

### 5. 评审与确认

- 组织需求评审会议
- 记录评审意见与修改记录
- 获得利益相关方签字确认

### 门禁 G1

| # | 门禁项 | 类型 |
|---|--------|------|
| G1.1 | 所有需求项有唯一 ID | 评审确认 |
| G1.2 | 每个需求有明确验收标准 | 评审确认 |
| G1.3 | 非功能需求有量化指标 | 评审确认 |
| G1.4 | 利益相关方评审通过 | 评审确认 |
| G1.5 | 文档已归档到 `docs/tasks/` | 评审确认 |

---

## Phase 2: 方案设计

**ID:** `solution-design`
**版本:** 1.0.0
**来源:** `./skills/solution-design/SKILL.md` (项目定制)

### 输入/输出

- **Inputs:** SPEC.md
- **Outputs:** DESIGN.md
- **Outputs:** DECISIONS.md
- **Outputs:** 架构图

### 执行步骤

### 0.5 社区调研

   - star 数 > 1000
   - 最近 6 个月有更新
   - 有清晰的文档和示例

   - Apple 官方（WWDC、Sample Code）
   - Google（Android 官方、Material Design）
   - 字节、美团、阿里等国内大厂的技术博客

   - WWDC Session
   - 技术博客（Ray Wenderlich、Kodeco、Medium）
   - 开源项目的 README 和实现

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

### 门禁 G2

| # | 门禁项 | 类型 |
|---|--------|------|
| G2.1 | 所有需求项有对应的技术方案 | 评审确认 |
| G2.2 | 架构决策有 ADR 记录 | 评审确认 |
| G2.3 | 数据模型有 TypeScript 类型定义 | 评审确认 |
| G2.4 | API 契约有输入/输出/错误码说明 | 评审确认 |
| G2.5 | Tech Lead 评审通过 | 评审确认 |
| G2.6 | 文档已归档到 `docs/tasks/` | 评审确认 |

---

## Phase 3: iOS 研发实现

**ID:** `implementation/ios`
**版本:** 1.0.0
**来源:** `/Users/javis/.agent-platform/nodes/implementation-ios/latest/SKILL.md` (全局引用)

### 输入/输出

- **Inputs:** DESIGN.md
- **Outputs:** 源代码
- **Outputs:** 单元测试

### 执行步骤

### 1. 准备开发环境

- 从 master/main 创建 `feat/<feature>` 分支
- 确认依赖已安装（`pod install` 或 `swift package resolve`）
- 确认构建通过（`xcodebuild build`）

### 1.5 编码原则

   - 好处：便于测试、便于替换实现、解耦

   - 好处：灵活可定制、便于测试、便于切换环境

   - 好处：快速交付、避免过度设计、预留扩展空间

   - 好处：减少维护成本、避免技术债务、保持代码简洁

### 2. 按设计文档实现功能

- 遵循设计文档中的架构和模块划分
- 新增模块按功能组织：
  - Views → `Sources/Views/`
  - ViewModels → `Sources/ViewModels/`
  - Models → `Sources/Models/`
  - Services → `Sources/Services/`
- 每个文件保持单一职责，代码量控制在 300 行以内
- 使用 SwiftUI 优先，UIKit 仅在必要时使用

### 2.5 Checkpoint 驱动开发

```
Checkpoint 1: 编码 → xcodebuild 验证 → 单测 → 自检 → commit
Checkpoint 2: 编码 → xcodebuild 验证 → 单测 → 自检 → commit
...
```

- **正确性**：边界条件、空值处理、错误路径
- **测试覆盖**：关键路径有测试、失败路径有测试
- **可维护性**：命名清晰、无冗余代码、符合 Swift 风格指南
- **架构合规**：模块职责单一、依赖方向正确、符合 MVVM/MVI

```bash
xcodebuild build -scheme <Scheme> -destination 'platform=iOS Simulator,name=iPhone 15'
```

### 3. 编写单元测试

- 使用 XCTest 框架，测试文件与源文件对应
- 覆盖正常路径、边界条件、错误处理
- 目标覆盖率 ≥ 80%

```bash
# 运行测试
xcodebuild test -scheme <Scheme> -destination 'platform=iOS Simulator,name=iPhone 15'
```

### 门禁 G3

| # | 门禁项 | 类型 |
|---|--------|------|
| G3.1 | xcodebuild build 成功（0 error） | 评审确认 |
| G3.2 | xcodebuild test 通过 | 评审确认 |
| G3.3 | 代码覆盖率 ≥ 80% | 评审确认 |
| G3.4 | 无编译警告 | 评审确认 |
| G3.5 | 代码自审完成 | 评审确认 |

---

## Phase 4: iOS 测试验证

**ID:** `testing/ios`
**版本:** 1.0.0
**来源:** `/Users/javis/.agent-platform/nodes/testing-ios/latest/SKILL.md` (全局引用)

### 输入/输出

- **Inputs:** 源代码
- **Inputs:** 单元测试
- **Inputs:** 验收标准
- **Outputs:** test-report.json
- **Outputs:** 覆盖率报告
- **Outputs:** 缺陷清单

### 执行步骤



### 门禁 G4

| # | 门禁项 | 类型 |
|---|--------|------|
| G4.1 | 所有单元测试通过 | 自动检查 |
| G4.2 | UI 测试通过 | 自动检查 |
| G4.3 | 代码覆盖率 ≥ 80% | 评审确认 |
| G4.4 | 无 P0/P1 级别缺陷遗留 | 评审确认 |
| G4.5 | 验收标准逐条验证完成 | 自动检查 |
| G4.6 | 测试报告已生成并归档 | 自动检查 |

---

## Phase 5: 代码评审

**ID:** `code-review`
**版本:** 1.0.0
**来源:** `/Users/javis/.agent-platform/nodes/code-review/latest/SKILL.md` (全局引用)

### 输入/输出

- **Inputs:** 源代码
- **Inputs:** 测试报告
- **Inputs:** 设计文档
- **Outputs:** REVIEW.md
- **Outputs:** 审批结果

### 执行步骤

### 1. 查看变更范围

```bash
git diff master...feat/<feature> --stat
git log master..feat/<feature> --oneline
```

- 变更文件数与代码行数
- 是否涉及核心模块或公共接口
- 是否有破坏性变更

### 2. 对照设计文档审查

- 实现是否符合 `DESIGN-<feature>.md` 中的技术方案
- 数据模型是否与设计的 TypeScript 类型一致
- API 契约是否按设计实现

### 3. 代码质量检查

- **正确性：** 逻辑是否正确，边界条件是否处理
- **可读性：** 命名是否清晰，注释是否必要且准确
- **可维护性：** 是否遵循单一职责，是否有过度抽象
- **安全性：** 是否有敏感信息泄露、注入风险
- **性能：** 是否有明显的性能问题

### 4. 验证测试覆盖

```bash
cd ts-harness && pnpm test:run -- --coverage
```

- 新增代码是否有对应测试
- 测试用例是否有意义
- 边界条件是否覆盖

### 6. 提供反馈

- 区分 must-fix（阻塞合并）和 nit（建议改进）
- 对每条评论说明原因与建议修改
- 使用 `REVIEW.md` 记录评审结果

### 门禁 G5

| # | 门禁项 | 类型 |
|---|--------|------|
| G5.1 | 代码符合设计文档 | 评审确认 |
| G5.2 | 通过 REVIEW-CHECKLIST 所有 must 项 | 评审确认 |
| G5.3 | 测试覆盖率 ≥ 80% | 自动检查 |
| G5.4 | 构建与类型检查通过 | 自动检查 |
| G5.5 | 至少一名评审人批准 | 评审确认 |
| G5.6 | REVIEW.md 已归档 | 评审确认 |

---

## Phase 6: 集成发布

**ID:** `release`
**版本:** 1.0.0
**来源:** `/Users/javis/.agent-platform/nodes/release/latest/SKILL.md` (全局引用)

### 输入/输出

- **Inputs:** 源代码
- **Inputs:** 测试报告
- **Inputs:** 评审结果
- **Outputs:** 构建产物
- **Outputs:** RELEASE.md
- **Outputs:** 部署日志

### 执行步骤

### 4. 预部署检查

- [ ] 版本号已更新（package.json）
- [ ] CHANGELOG 已更新
- [ ] 数据库迁移脚本已就绪（如有）
- [ ] 环境变量配置已同步
- [ ] 回滚方案已准备

### 5. 部署到 staging

- 部署到预发布环境
- 执行冒烟测试
- 验证核心功能正常

### 6. 部署到生产

- 确认 staging 验证通过
- 执行生产部署
- 监控部署日志与错误率
- 验证核心功能在生产环境正常

### 7. 知识沉淀

   - 踩过的坑（错误和解决方案）
   - 最佳实践（验证有效的做法）
   - 技术决策（为什么选择 A 而不是 B）
   - 性能优化（发现了什么性能问题，如何解决的）

   - 文件名格式：`YYYY-MM-DD-<topic>.md`
   - 包含：背景、问题、解决方案、经验教训

   - 如果知识库中已有相关知识，更新它
   - 如果是新知识，创建新条目

   - 重要经验应该在团队内分享
   - 定期回顾知识库，淘汰过时内容

### 门禁 G6

| # | 门禁项 | 类型 |
|---|--------|------|
| G6.1 | master 构建通过 | 自动检查 |
| G6.2 | 全量测试通过 | 自动检查 |
| G6.3 | RELEASE-CHECKLIST 全部勾选 | 评审确认 |
| G6.4 | staging 冒烟测试通过 | 自动检查 |
| G6.5 | 生产环境验证通过 | 自动检查 |
| G6.6 | 无 P0/P1 级别回滚 | 评审确认 |

---

## Agent 协调机制

> 多 Agent 协作开发时，使用 `agent-coordination/` 目录进行任务协调。

### 目录结构

```
agent-coordination/
├── claims/              # 任务认领记录
├── tasks/               # 任务列表
│   ├── README.md        # 任务说明
│   └── backlog.md       # 待办任务
├── announcements/       # 公告
├── notes/               # 笔记
└── tools/               # 工具脚本
    ├── claim.sh         # 认领任务
    ├── done.sh          # 完成任务
    └── status.sh        # 查看状态
```

### 任务类型

| 类型 | 前缀 | 说明 |
|------|------|------|
| Screen | S- | 屏幕/界面任务 |
| Engine | E- | 引擎/核心任务 |
| Component | C- | 组件任务 |
| Bug | B- | Bug 修复 |
| Research | R- | 调研任务 |

### 使用方式

```bash
# 认领任务
make agent-claim TASK=S-001 AGENT=Atlas-1

# 完成任务
make agent-done TASK=S-001 COMMIT=abc1234 EVIDENCE="tests passed"

# 查看状态
make agent-status
```

### 协调规则

1. **一个任务只能被一个 Agent 认领**
2. **完成任务必须提供 commit hash 和证据**
3. **重要变更需要发布公告**
4. **Owner bugs 优先级最高**

### 与工作流集成

Agent 协调机制与 WORKFLOW.md 的 6 个 Phase 集成：

- **Phase 1-2（需求/设计）**：创建 R-（Research）任务
- **Phase 3（研发）**：创建 E-（Engine）、C-（Component）任务
- **Phase 4（测试）**：创建 B-（Bug）任务
- **Phase 5（评审）**：创建 S-（Screen）任务
- **Phase 6（发布）**：发布公告到 `announcements/`

---


