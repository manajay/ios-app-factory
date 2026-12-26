# 调研任务清单

> 调研前必读：[INTROSPECTION.md](../INTROSPECTION.md) 了解项目架构

## 进行中

- 🔄 **原生复杂页面方案调研**（对标 ComponentFlow / KwaiComponent）
  - 开始时间：2026-12-26
  - 负责人：工程师
  - 目标：设计 Container + Component 架构，用于 Chat/Feed/直播等高性能场景
  - 产出：`native-complex-page-design.md`（待创建）

## 待开始

- 📋 **React Native 集成评估**
  - 预计开始：原生方案验证后
  - 目标：技术选型、集成方案、与 FlexKit 的关系
  - 产出：`react-native-evaluation.md`（待创建）

## 已完成

- ✅ **Telegram 吸纳可行性分析**（2026-12-21）
  - 产出：[telegram-absorption-roadmap.md](../telegram-absorption-roadmap.md)
  - 结论：精简版优先（Combine 替代自建 Signal、GRDB 替代 Postbox），不引入 ComponentFlow

- ✅ **双方向 App 研究**（2026-12-20）
  - 产出：[app-directions-research.md](../app-directions-research.md)
  - 结论：底层能力覆盖金融安全型（银行）和内容消费型（抖音）两种极端形态

- ✅ **Bazel 构建评估**（2026-12-19）
  - 产出：[bazel-evaluation.md](../bazel-evaluation.md)
  - 结论：当前 62 targets / 23K LOC 远低于阈值，暂不引入

- ✅ **Telegram ComponentFlow 源码分析**（2026-12-26）
  - 产出：本目录（待补充详细文档）
  - 结论：ComponentFlow 是声明式 UI 框架（类似 SwiftUI），与 KwaiComponent（业务组件化架构）定位不同

## 调研规范

1. **调研前必查**：本目录是否已有相关调研，避免重复
2. **调研产出**：每个调研任务一个 `.md` 文件，包含背景、方案对比、结论、建议
3. **结论更新**：调研结论如影响架构决策，同步更新 INTROSPECTION.md 的「已决策问题」
