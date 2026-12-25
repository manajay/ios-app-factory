# Bazel vs SPM 编译评估报告

**日期**: 2026-12-25
**结论**: ❌ 不推荐迁移 Bazel — 当前规模 SPM 性能完全足够

---

## 一、项目现状量化

| 指标 | 数值 |
|------|------|
| Swift Package 数量 | 4 (Core, UI, Media, Debug) |
| Target 总数 | 62 (34 主 target + 28 test target) |
| 源文件数 | 131 源文件 + 46 测试文件 = 177 |
| 代码量 | ~15.4K LOC (源) + ~7.4K LOC (测试) ≈ **22.8K LOC** |
| 外部依赖 | 4 个 (Alamofire, GRDB, CocoaLumberjack, Kingfisher) |
| 包间依赖 | UI → Core, Media → Core (深度 = 1 层) |

## 二、编译时间测量

### Clean Build (删除 .build 后)

| Package | 编译时间 | 源文件 | LOC |
|---------|---------|--------|-----|
| Core | 23s | 62 | 9.2K |
| UI | 23s | 44 | 6.2K |
| Media | 20s | 19 | 6.7K |
| Debug | N/A | 6 | 0.8K (UIKit-only) |
| **总计 (串行)** | **66s** | 131 | 22.8K |
| **总计 (并行)** | **~24s** | — | 外部依赖下载占主要时间 |

### Incremental Build (修改 1 个文件)

| Package | 增量编译 |
|---------|---------|
| Core | <1s (0.93s) |
| UI | <1s (0.55s) |
| Media | <1s (0.76s) |

### 关键观察

1. **增量编译极快** — SPM 的 Swift driver 集成做了良好的 target 级增量
2. **Clean build 瓶颈在外部依赖** — Alamofire/GRDB/Kingfisher 首次下载+编译占 ~50% 时间
3. **Core 是最大包** (16 targets, 9.2K LOC)，但编译仍 <25s
4. **包间依赖深度 = 1** — 没有复杂的传递依赖链

## 三、Telegram 对比

| 维度 | Telegram iOS | 我们的项目 | 倍数 |
|------|-------------|-----------|------|
| 模块数 | 280+ Bazel targets | 62 SPM targets | 4.5x |
| 代码量 | ~500K+ LOC Swift + C++ | ~23K LOC | 22x |
| 外部依赖 | 26 Git Submodules (含 C/C++) | 4 个 SPM 包 | 6.5x |
| Clean build | 30+ 分钟 (首次) | ~66s | 27x |
| 增量 build | 10-30s (Bazel 缓存) | <1s | - |

**Telegram 迁移 Bazel 的理由**: 280+ 模块 + C++ 混合 + 26 submodules → 30 分钟 clean build
**我们的现状**: 62 targets + 纯 Swift + 4 deps → 66s clean build

## 四、Bazel 收益分析

### Bazel 能提供的

| 能力 | 收益 | 当前 SPM 是否已有 |
|------|------|------------------|
| 内容寻址缓存 | 相同输入跳过编译 | ✅ SPM 已有 (incremental) |
| Remote Cache | CI 间共享编译产物 | ❌ SPM 无此能力 |
| Remote Execution | 分布式编译 | ❌ SPM 无此能力 |
| 细粒度依赖追踪 | 文件级增量而非 target 级 | ⚠️ SPM 有 target 级增量 |
| 跨语言构建 | Swift + C/C++ 混合 | 不需要 (纯 Swift) |

### Bazel 的成本

| 成本项 | 预估 |
|--------|------|
| BUILD 文件编写 | 62 个 target × 平均 30 行 = ~1860 行 BUILD |
| 学习曲线 | 团队需要 1-2 周学习 Starlark + Bazel 概念 |
| 工具链维护 | rules_swift + rules_apple 版本升级 |
| Xcode 集成 | 需要 Tulsi 或 XcodeGen 桥接 |
| CI 改造 | 全量重写 CI 配置 |

## 五、迁移阈值评估

### 推荐迁移 Bazel 的条件（满足 3 个以上才值得）

- [ ] Target 数 > 150
- [ ] 代码量 > 200K LOC
- [ ] Clean build > 5 分钟
- [ ] 需要 Remote Cache / Remote Execution
- [ ] 有 C/C++ 混合编译需求
- [ ] 团队 > 10 人并行开发

**我们当前**: 0/6 条件满足

### 未来触发点

当项目发展到以下规模时重新评估:

| 时间 | 预期规模 | 是否迁移 |
|------|---------|---------|
| 现在 | 4 packages, 62 targets, 23K LOC | ❌ |
| 1 年后 | 15 packages, 150 targets, 100K LOC | ⚠️ 评估 |
| 2 年后 | 30 packages, 300 targets, 300K LOC | ✅ 考虑 |

## 六、替代优化方案

在达到 Bazel 迁移阈值前，可先做这些优化:

### 6.1 SPM 编译优化 (零成本)

```swift
// 1. 减少模块间依赖 — 已做到 (深度=1)
// 2. 使用 internal import 减少暴露面
// 3. 减少泛型/协议 witness table 开销

// 4. 分离重型依赖 (GRDB 只在 Persistence target)
// 当前状态: ✅ 已实现 — GRDB 不污染其他 targets
```

### 6.2 CI 缓存优化

```yaml
# GitLab CI 缓存 .build 目录
cache:
  key: "$CI_COMMIT_REF_SLUG"
  paths:
    - Packages/*/Package.resolved
    - Packages/*/.build/

# 或使用 xcodebuild archive 的 DerivedData 缓存
```

### 6.3 Xcode Cloud / 远程构建

如果需要更快的 CI:
- Xcode Cloud 自动缓存 DerivedData
- 或使用 BuildCache / Bazel 的 Remote Cache (仅缓存，不迁移构建系统)

## 七、结论

### 不推荐现在迁移 Bazel

**原因**:
1. 增量编译 <1s，开发者体验已经很好
2. Clean build 66s 完全可接受
3. 迁移成本 (BUILD 文件 + 学习曲线 + CI 改造) >> 收益
4. 纯 Swift 项目，不需要 Bazel 的跨语言能力

### 建议

1. **短期** (现在): 保持 SPM，优化 CI 缓存
2. **中期** (100K LOC 时): 评估 SPM 的 Remote Cache 方案 (如 [swift-build-tools](https://github.com/swiftlang/swift-build))
3. **长期** (200K+ LOC): 如果 clean build 超过 5 分钟，启动 Bazel 迁移评估

### 参考

- [Telegram iOS 为什么用 Bazel](https://github.com/TelegramMessenger/Telegram-iOS/issues/152)
- [Migrating to Bazel for iOS](https://blog.aspect.dev/migrating-to-bazel-for-ios)
- [SPM vs Bazel benchmark](https://github.com/keith/swift-build-benchmarks)
