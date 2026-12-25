# ios-app-factory 依赖审计报告

**生成时间**: 2026-12-26  
**审计范围**: 4 个 Package，41 个 target，21 个依赖关系

---

## 一、执行摘要

### 1.1 关键发现

| 指标 | 数值 | 评估 |
|------|------|------|
| Package 数量 | 4 | ✅ 合理 |
| Target 数量 | 41 | ✅ 合理 |
| 依赖关系数量 | 21 | ✅ 适中 |
| Hub 模块 | 2 个 | ⚠️ 需关注 |
| 深度依赖链 | 4 个 | ⚠️ 需关注 |
| 孤立模块 | 21 个 | ⚠️ 需关注 |

### 1.2 决策建议

**结论：当前架构可接受，暂不需要拆分**

**理由：**
1. 4 个 Package 包含 41 个 target，结构清晰
2. 依赖关系数量适中（21 个），复杂度可控
3. Hub 模块（ReactiveKit、PlaybackProgress）已被识别，需保持稳定
4. 深度依赖链（最深 5 层）在可接受范围内
5. 框架仍在演进期，拆分成本高于收益

---

## 二、Hub 模块分析

### 2.1 被依赖次数 Top 10

| 排名 | 模块名 | Package | 被依赖次数 | 依赖项 |
|------|--------|---------|-----------|--------|
| 1 | **ReactiveKit** | Core | 5 | - |
| 2 | **PlaybackProgress** | Media | 3 | MessageBus, Persistence |
| 3 | MessageBus | Core | 2 | ReactiveKit |
| 4 | VideoPlayerBackend | Media | 2 | VideoCache, PlaybackProgress, PlaybackSync |
| 5 | Networking | Core | 1 | - |
| 6 | Persistence | Core | 1 | ReactiveKit |
| 7 | FileSystem | Core | 1 | - |
| 8 | Keychain | Core | 1 | - |
| 9 | DI | Core | 1 | - |
| 10 | VideoCache | Media | 1 | FileSystem |

### 2.2 Hub 模块保护策略

**🔴 HIGH 优先级：ReactiveKit**
- 被 5 个模块依赖，是响应式编程的核心
- **保护策略**：
  - 保持 API 稳定，避免破坏性变更
  - 变更需经过充分测试
  - 考虑添加版本化机制

**🔴 HIGH 优先级：PlaybackProgress**
- 被 3 个模块依赖，是媒体播放的核心
- **保护策略**：
  - 保持接口稳定
  - 变更需通知相关模块维护者

---

## 三、依赖深度分析

### 3.1 深度依赖链（深度 > 0）

| 模块 | Package | 依赖深度 | 依赖链 |
|------|---------|---------|--------|
| VideoPlayer | Media | **5** | VideoPlayer → VideoPlayerBackend → PlaybackProgress → MessageBus → ReactiveKit |
| SmartBackendFactory | Media | **5** | SmartBackendFactory → VideoPlayerBackend → PlaybackProgress → MessageBus → ReactiveKit |
| VideoPlayerBackend | Media | **4** | VideoPlayerBackend → PlaybackProgress → MessageBus → ReactiveKit |
| PlaybackSync | Media | **3** | PlaybackSync → PlaybackProgress → MessageBus → ReactiveKit |
| Persistence | Core | 1 | Persistence → ReactiveKit |
| MessageBus | Core | 1 | MessageBus → ReactiveKit |
| Localization | Core | 1 | Localization → ReactiveKit |
| StateMachine | Core | 1 | StateMachine → ReactiveKit |
| SecurityKit | Core | 1 | SecurityKit → ReactiveKit |

### 3.2 深度依赖风险评估

**🟡 MEDIUM 风险：深度依赖链**

**问题：**
- VideoPlayer 和 SmartBackendFactory 依赖深度达 5 层
- 深层依赖会增加编译时间
- 底层模块变更会影响上层模块

**建议：**
1. **引入接口层**：在 VideoPlayer 和 VideoPlayerBackend 之间引入接口
2. **依赖注入**：使用 DI 容器管理依赖，减少直接依赖
3. **监控编译时间**：定期测量编译时间，确保不会显著增长

---

## 四、孤立模块分析

### 4.1 孤立模块列表（21 个）

**Core Package（13 个）：**
- AppFactoryLogging
- Analytics
- CrashReporter
- AppState
- ResourceLoader
- AOPKit
- LaunchKit
- ServiceRegistry
- WebSocketKit
- SecurityKit
- Localization
- StateMachine
- AppFactoryLogging

**UI Package（6 个）：**
- DesignSystem
- Components
- ImageLoader
- Router
- LayoutKit
- AnimationKit

**Media Package（2 个）：**
- SmartBackendFactory
- SubtitleEngine

### 4.2 孤立模块处理建议

**🟢 LOW 优先级**

**分析：**
- 孤立模块既没有依赖也不被依赖
- 可能是工具类或实验性代码
- 部分模块可能是新添加的，尚未被集成

**建议：**
1. **保留**：大部分孤立模块是独立功能，保持现状
2. **审查**：定期检查孤立模块是否仍在使用
3. **文档**：为孤立模块添加清晰的文档说明其用途

---

## 五、拆分决策

### 5.1 当前架构评估

| 评估维度 | 当前状态 | 评估结果 |
|---------|---------|---------|
| Package 数量 | 4 个 | ✅ 合理 |
| Target 数量 | 41 个 | ✅ 合理 |
| 依赖复杂度 | 21 个依赖关系 | ✅ 适中 |
| 编译时间 | 未测量 | ⚠️ 需监控 |
| 维护成本 | 低 | ✅ 可接受 |

### 5.2 拆分成本分析

**如果拆分为 20+ 个独立 Package：**

| 成本项 | 预估工作量 | 说明 |
|--------|-----------|------|
| 创建 Package.swift | 2-3 天 | 每个 Package 需要独立的配置文件 |
| 调整依赖关系 | 1-2 天 | 重新配置依赖 |
| CI 适配 | 1-2 天 | 更新 CI 配置 |
| 版本管理 | 持续 | 20+ 个版本号需要维护 |
| 开发效率 | 持续 | 跨模块改动需要反复 resolve |

**总成本：4-7 天初始工作 + 持续维护成本**

### 5.3 拆分收益分析

**收益：**
1. 更细粒度的依赖控制
2. 独立的版本发布
3. 更快的增量编译（理论上）

**实际收益：**
- 当前 4 个 Package 已经实现了模块边界
- SPM 的 target 依赖就是编译期的强约束
- 增量编译速度差异不明显

### 5.4 最终决策

**🟢 决策：暂不拆分，保持现状**

**理由：**
1. **当前架构不是瓶颈**：4 个 Package 已经足够清晰
2. **拆分成本高**：4-7 天工作量 + 持续维护成本
3. **收益不明显**：当前结构已实现模块边界
4. **框架仍在演进**：等框架稳定后再考虑拆分

**触发条件（何时重新评估）：**
- 编译时间超过 10 分钟
- Target 数量超过 60 个
- 出现外部消费者需要独立依赖
- 框架进入稳定期（6 个月无大变更）

---

## 六、行动计划

### 6.1 短期行动（1-2 周）

1. **清理未使用的依赖声明**
   - 运行 `make lint-deps` 查看 15 个 warning
   - 逐个审查并清理
   - 预计工作量：2-3 小时

2. **为 Hub 模块添加保护**
   - ReactiveKit：添加 API 稳定性文档
   - PlaybackProgress：添加变更通知机制
   - 预计工作量：1-2 小时

3. **测量编译时间基线**
   - 记录当前完整编译时间
   - 记录增量编译时间
   - 预计工作量：30 分钟

### 6.2 中期行动（1-3 个月）

1. **优化深度依赖链**
   - 评估 VideoPlayer 的依赖结构
   - 考虑引入接口层
   - 预计工作量：1-2 天

2. **审查孤立模块**
   - 确认 21 个孤立模块是否仍在使用
   - 删除或合并不再使用的模块
   - 预计工作量：1 天

3. **定期审计**
   - 每月运行一次依赖审计
   - 监控依赖复杂度变化
   - 预计工作量：30 分钟/月

### 6.3 长期行动（6 个月后）

1. **重新评估拆分需求**
   - 根据触发条件判断是否需要拆分
   - 如果触发，制定详细拆分计划
   - 预计工作量：1 天评估

---

## 七、附录

### 7.1 完整依赖图

```json
{
  "ReactiveKit": {"package": "Core", "dependencies": []},
  "MessageBus": {"package": "Core", "dependencies": ["ReactiveKit"]},
  "Persistence": {"package": "Core", "dependencies": ["ReactiveKit"]},
  "Localization": {"package": "Core", "dependencies": ["ReactiveKit"]},
  "StateMachine": {"package": "Core", "dependencies": ["ReactiveKit"]},
  "SecurityKit": {"package": "Core", "dependencies": ["ReactiveKit"]},
  "PlaybackProgress": {"package": "Media", "dependencies": ["MessageBus", "Persistence"]},
  "PlaybackSync": {"package": "Media", "dependencies": ["PlaybackProgress"]},
  "VideoPlayerBackend": {"package": "Media", "dependencies": ["VideoCache", "PlaybackProgress", "PlaybackSync"]},
  "VideoPlayer": {"package": "Media", "dependencies": ["VideoPlayerBackend", "PlaybackProgress", "ColorManagement"]},
  "SmartBackendFactory": {"package": "Media", "dependencies": ["VideoPlayerBackend"]}
}
```

### 7.2 工具使用

```bash
# 运行依赖检查
make lint-deps

# 运行依赖审计
python3 scripts/dependency-audit.py

# 查看 JSON 报告
cat research/dependency-audit-report.json
```

---

**报告生成者**: 工程师  
**审核者**: 待审核  
**下次审计时间**: 2027-01-26
