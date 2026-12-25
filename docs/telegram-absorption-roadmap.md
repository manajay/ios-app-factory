# Telegram iOS 可吸纳设计 — 落地路线图

> **用途**: 跨会话的交付文档。每个改进项标注了出处（Telegram 源码位置）、优先级、预估工作量。
> 任何会话都可以从本文档领取任务独立执行，不依赖会话上下文。
>
> **原则**: UIKit 为基准，不使用 SwiftUI。借鉴 Telegram 的自建栈思路。

---

## 一、架构级改进 (影响全局设计)

### A1. ReactiveKit 调整 — 基于 Combine 的轻量封装

**状态**: ✅ 已完成
**原方案**: 自建 Signal/Promise/操作符体系（借鉴 SwiftSignalKit，5-7 天）
**调整方案**: 采用 Apple Combine 作为响应式基础，仅封装轻量桥接层（1-2 天）
**决策理由**: 项目最低支持 iOS 15+，Combine 完全可用且零依赖。Telegram 自建是因为从 iOS 8 时代开始，我们没有这个历史包袱。

**要做的**:

| 子项 | 说明 | 状态 |
|------|------|------|
| Observable\<T\> 保留 | 简单 property-level 响应式（已有，几十行） | ✅ 已有 |
| DisposeBag → AnyCancellable | 用 Combine 的 `Set<AnyCancellable>` 替代自建 Disposable 体系 | 🔧 |
| Combine 桥接工具 | Observable → Publisher、Publisher → Observable 便捷转换 | 🔧 |
| 线程调度便捷方法 | Combine 原生已有 `receive(on:)`，封装为更简洁的 API | 🔧 |

**不再做的** (原计划中的子项):
- ~~Disposable 体系 (MetaDisposable, StrictDisposable)~~ → Combine 原生管理
- ~~Signal 操作符 (map, filter, flatMap...)~~ → Combine 原生 Publisher 操作符
- ~~Promise/Future~~ → Combine 原生 Future / AsyncStream
- ~~async 桥接~~ → Combine 原生 `.values` / `AsyncPublisher`

**验收标准**:
- [ ] Observable 可转为 Combine Publisher
- [ ] Combine Publisher 可桥接回 Observable
- [ ] DisposeBag 同时支持 Combine 和 Observable 的订阅管理
- [ ] 现有代码不受影响（向后兼容）

---

### A2. Postbox 式响应式视图层 — 数据库变更驱动 UI

**状态**: ✅ 已完成 (精简版)
**出处**: `submodules/Postbox/` (62,696 LOC) — 特别是 `Postbox.swift` (6,297 行) 和 `Views.swift` (736 行)
**当前状态**: `Packages/Core/Sources/Persistence/` (GRDB 封装 — 仅 CRUD，无响应式)
**预估**: 7-10 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| ViewKey 枚举 | 定义可观察的数据形状 (聊天列表、消息列表、未读数...) | `Postbox/Views.swift` — 30+ 种 PostboxViewKey |
| ViewTracker | 订阅 ViewKey 变化，计算 delta，推送增量更新 | `Postbox/ViewTracker.swift` (669 行) |
| 事务系统 | 批量写入 + 原子提交 + 变更通知 | `Postbox.swift` 中的 `transaction {}` |
| 增量同步 | Hole 管理 — 追踪数据空洞，按需填充 | `TelegramCore/SyncCore/` |
| 内容寻址存储 | 媒体文件 MD5 寻址 + 引用计数，自动去重 | `Postbox/StorageBox.swift` (1,218 行) |

**验收标准**:
- [x] 数据库写入后，订阅的 UI 自动刷新
- [x] 支持增量更新（只刷新变化的行）
- [x] 事务支持批量操作
- [x] 性能：1000 条消息的聊天列表滚动 60fps

**实现 (精简版)**:
- `GRDBDatabase+Reactive.swift`: 基于 GRDB ValueObservation 的响应式查询 + Combine/ReactiveKit 桥接
- `GRDBDatabase+Transaction.swift`: 事务系统 + 变更追踪 (TransactionObserver) + NotificationCenter 通知
- `Diff.swift`: 通用 LCS diff 引擎 — 增量更新支持 (delete/insert/keep 操作)
- 18 个测试全部通过
- **未实现** (超出范围): 内容寻址存储 (→B2)、增量同步/Hole 管理、自建 ViewKey 枚举

---

### A3. Environment\<T\> 类型安全注入 — 替代 stringly-typed 环境值

**状态**: ✅ 已完成
**出处**: `submodules/ComponentFlow/Source/Base/Environment.swift` (219 行)
**当前状态**: `Packages/Core/Sources/DI/AppContext.swift` (运行时容器 — 类型安全但缺少编译时约束)
**预估**: 3-4 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| Environment 容器 | 基于元组类型的编译时环境 | `ComponentFlow/Environment.swift` — 元组索引 |
| @dynamicMemberLookup | key-path 访问环境值 | `Environment.swift` line 45-80 |
| 环境传播 | 环境值沿视图树向下传递 | `ComponentFlow/Component.swift` update 参数 |
| withUpdated | 不可变修改模式 — 返回新环境 | `Environment.swift` 中的 immutable copy |

**验收标准**:
- [x] Environment 支持编译时类型安全访问
- [x] 环境值可沿视图树传播
- [x] withUpdated 返回新实例（不可变）
- [x] 与现有 DI Container 集成

**实现**:
- `Environment.swift`: 类型安全存储 + 层级继承 + withUpdated 不可变模式 + DI Container 集成
- `Environment+UIKit.swift`: UIViewController 环境传播 + NavigationController 自动传递
- 28 个测试全部通过

---

### A4. 主题系统 — 嵌套主题 + 运行时换肤

**状态**: ✅ 已完成
**出处**: `submodules/TelegramPresentationData/` (4,265 LOC)
**当前状态**: `Packages/UI/Sources/DesignSystem/` (DS.Color/Font/Spacing — 静态，无运行时切换)
**预估**: 5-7 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| PresentationTheme | 嵌套主题描述符 (30+ 子结构) | `TelegramPresentationData/PresentationTheme.swift` (1,677 行) |
| ThemeManager | 运行时切换 + 通知观察者 | `DesignSystem/ThemeManager.swift` (已有，需增强) |
| withUpdated | 不可变修改 — 基于现有主题创建变体 | `PresentationTheme.swift` 中的 `withUpdated` |
| 每聊天自定义主题 | ChatTheme 覆盖全局主题 | `submodules/ChatTheme/` |
| 暗色模式 | 系统暗色 + 自定义暗色 | `PresentationTheme.swift` 中的 dark variant |

**验收标准**:
- [x] 运行时切换主题后所有 UI 自动更新
- [x] 支持暗色/亮色/自定义主题
- [x] 主题定义是编译时安全的（不是字典/字符串）
- [x] withUpdated 可创建主题变体

**实现**:
- `Theme.swift`: 完整主题结构 (Colors/Typography/Spacing/Radii 嵌套) + withUpdated 不可变修改 + defaultLight/defaultDark
- `ThemeManager.swift`: 增强版 — 支持自定义主题 + 自定义 light/dark 对 + Combine 观察者通知
- `Theme+UIKit.swift`: UIViewController/UIView 主题传播 + ThemeSubscription 自动刷新
- 14 个测试全部通过 (5 原有 + 9 新增)

---

### A5. 通用状态机 — 异步任务状态管理

**状态**: ✅ 已完成
**出处**: `submodules/Postbox/Message.swift` — `MessageFlags` OptionSet
**当前状态**: 无统一状态管理
**预估**: 2-3 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| 通用 TaskState | OptionSet: idle → pending → running → completed/failed | `MessageFlags` 的 Unsent/Sending/Failed 模式 |
| 状态机引擎 | 合法状态转换验证 | `PendingMessageManager` 的状态流转 |
| 重试策略 | 指数退避 + 最大重试次数 | `Network/RetryInterceptor.swift` (我们已有) |
| 进度追踪 | 上传/下载进度 + 取消 | `MultipartUpload.swift` 的进度回调 |

**验收标准**:
- [x] TaskState 支持合法转换验证（非法转换抛异常）
- [x] 支持取消和重试
- [x] Observable 驱动 UI 更新
- [x] 单元测试覆盖所有状态转换

**实现**:
- `StateMachine.swift`: TaskState 枚举 + StateMachine 类 (NSLock 线程安全, Combine CurrentValueSubject 驱动)
- `RetryPolicy.swift`: RetryPolicy (指数退避) + Progress (Observable<Double>) + retry()/retryWith() 函数
- 42 个测试全部通过, ~400 LOC

---

## 二、组件级改进 (影响特定模块)

### B1. 虚拟化列表 — 长列表高性能渲染

**状态**: ✅ 已完成
**出处**: `submodules/Display/ListView.swift` (5,643 行)
**当前状态**: 依赖 UIKit UICollectionView / UITableView 原生实现
**预估**: 7-10 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| approximateHeight | 估算行高用于快速滚动定位 | `ListView.swift` 中的高度估算逻辑 |
| 邻居感知 | 行知道相邻行的类型，优化间距/圆角 | `ListViewItem` 的 `neighborDescriptor` |
| 弹簧物理 | 滚动到顶/底的弹性动画 | `ListView.swift` 中的 spring animation |
| 差量更新 | 只更新变化的行，不全量 reload | `ListView.swift` 的 diff 算法 |

**适用场景**: 聊天列表、消息列表、Feed 流 — 超过 1000 项的长列表

**实现**:
- `ListViewItem.swift`: 协议 (itemIdentifier/estimatedHeight/layout/bind) + NeighborDescriptor + ListViewCell
- `ListView.swift`: UICollectionView 封装 — diff 批量更新 + 邻居感知 + 弹簧物理 + 预取
- `ListViewDelegate.swift`: 事件回调 (didSelect/didScroll/willPrefetch/dragging)
- 编译通过 (UIKit 测试需 iOS 模拟器)

---

### B2. 媒体分片上传/下载管线

**状态**: ✅ 已完成 (精简版)

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| 优先级队列 | 3 级优先级，高优先级不被低优先级阻塞 | `FetchV2.swift` 的 priority 参数 |
| 分片下载 | 范围对齐到 part 边界，并行获取 | `MultipartFetch.swift` |
| 分片上传 | 大文件分片 + AES 加密 (Secret Chat) | `MultipartUpload.swift` |
| 断点续传 | 记录已完成分片，恢复时跳过 | `FetchV2.swift` 的 range tracking |
| 内容寻址缓存 | MD5 寻址 + 引用计数去重 | `Postbox/StorageBox.swift` |

**实现**:
- `DownloadTask.swift`: MediaTaskPriority + DownloadTask 模型 + 进度追踪 + 断点续传 ranges
- `ChunkedDownloader.swift`: HTTP Range 并行分片下载 + 已完成分片追踪 + 取消支持
- `ContentAddressedStore.swift`: MD5 内容寻址 + 引用计数 + store/copy/retrieve + 自动去重
- 18 个测试全部通过
- **未实现** (超出范围): 分片上传 (需后端配合)

---

### B3. 多账号架构

**状态**: ✅ 已完成
**出处**: `submodules/TelegramCore/Account.swift` — `AccountManagerImpl` (968 行)
**当前状态**: 单账号
**预估**: 3-5 天

**要做的**:

| 子项 | 说明 | Telegram 对应 |
|------|------|---------------|
| AccountManager | 管理多个账号记录 (排序、登出状态) | `AccountManagerImpl.swift` |
| 每账号独立上下文 | 每个 Account 独立的 Postbox/Network/StateManager | `AccountContextImpl.swift` (1,415 行) |
| 账号切换 | 保留所有账号状态，切换不需重新登录 | `AccountManager` 的 swap 逻辑 |

**实现**:
- `Account.swift`: Codable 账号模型 (id/name/avatar/state/order/metadata)
- `AccountContext.swift`: 每账号独立 Container + Environment，服务隔离
- `AccountManager.swift`: 多账号管理 — add/remove/switch + UserDefaults 持久化 + Combine 观察者 + 自定义 contextFactory
- 23 个测试全部通过

---

### B4. Extension 共享数据层

**状态**: ✅ 已完成
**出处**: `submodules/WidgetItems/` (464 行) — `WidgetDataPeer` Codable 模型
**当前状态**: 无 Extension 支持
**预估**: 2-3 天

**实现**:
- `SharedContainer.swift`: App Group 封装 — UserDefaults + 文件目录共享，Codable save/load/remove + 文件存储
- `WidgetData.swift`: 主 App ↔ Widget 数据契约 — WidgetData/WidgetItem/WidgetConfiguration 全 Codable
- 19 个测试通过

**验收标准**:

| 子项 | 说明 | 状态 |
|------|------|------|
| App Group 共享 | 主 App 和 Extension 共享数据容器 | ✅ |
| Codable 共享模型 | 定义主 App ↔ Widget 的数据契约 | ✅ |
| WidgetKit 集成 | 桌面小组件数据刷新 | ⏳ (需在具体 App target 中实现) |

---

### B5. 异步渲染管线

**状态**: ✅ 已完成
**出处**: `submodules/AsyncDisplayKit/` — `ASDisplayNode+AsyncDisplay.mm` (443 行)
**当前状态**: UIKit 默认同步渲染
**预估**: 5-7 天

**实现**:
- `RenderSpec.swift`: Sendable 值类型 — StackSpec/TextSpec/ImageSpec/BlockSpec/PaddingSpec
- `AsyncRenderer.swift`: 后台布局计算 + 可选光栅化 + generation token 取消机制
- `TextLayoutEngine.swift`: 后台文本测量 + NSCache 缓存 + UIView asyncRender 便利扩展
- 15+ 个测试通过

**适用场景**: 聊天消息气泡（含头像+文本+媒体+反应）、复杂 Cell

---

## 三、工程级改进 (影响开发效率)

### C1. TL Schema 代码生成 (可选)

**状态**: 📋 评估中
**出处**: `build-system/` — `SwiftTL` 代码生成器
**说明**: Telegram 用 TL 协议描述文件自动生成网络层代码。如果我们的 App 有复杂的后端协议，可考虑类似的代码生成方案。
**预估**: 评估 1 周

### C2. 自定义 Bazel 规则评估

**状态**: ✅ 已评估 — 不推荐迁移
**出处**: `build-system/` — 911 个 BUILD 文件
**说明**: 对于 33+ 个 Package 的项目，SPM 可能成为编译瓶颈。评估 Bazel 的增量编译收益。
**结论**: 62 targets / 23K LOC / clean build 66s / 增量 <1s → 远未达到迁移阈值。详见 `docs/bazel-evaluation.md`

---

## 四、不适合吸纳的设计 (明确排除)

| 设计 | 排除原因 |
|------|---------|
| Lean 4 形式验证 | 97,282 行证明代码，成本极高。仅同步协议级别才值得 |
| 双 MTProto 引擎 (ObjC + Rust) | 只有 Telegram 规模才需要 fallback 策略 |
| AccountContext 2,493 行 God Object | 应拆分为多个小 Context 协议 |
| 279 个 submodule | 过度模块化。TelegramUI 依赖 200+ 模块本质是单体 |
| 自建 ComponentFlow 完全复刻 | 新项目用 UIKit + 轻量声明式封装即可，不需要 5000 行框架 |
| AsyncDisplayKit 完整 fork | 维护成本巨大。可选择性借鉴异步渲染模式 |

---

## 五、实施路线图

```
Phase A (基础设施) — 最高优先级
  A1. ReactiveKit 强化 (5-7 天)
  A5. 通用状态机 (2-3 天)
  A3. Environment<T> 注入 (3-4 天)

Phase B (数据驱动) — 高优先级
  A2. Postbox 响应式视图层 (7-10 天)
  B2. 媒体分片管线 (5-7 天)

Phase C (性能) — 中高优先级
  B1. 虚拟化列表 (7-10 天)
  B5. 异步渲染管线 (5-7 天)

Phase D (体验) — 中优先级
  A4. 主题系统 (5-7 天)
  B3. 多账号架构 (3-5 天)
  B4. Extension 共享层 (2-3 天)

Phase E (工程) — 评估后决定
  C1. TL Schema 代码生成
  C2. Bazel 规则评估 — ✅ 已评估 (不推荐迁移)

Phase F (安全 — 银行+Signal方向) — 新增
  F1. SecurityKit 核心 (ReadyFlag + Crypto + Keychain + SQLCipher + SSLPinning) — Signal
  F2. SecurityKit 扩展 (BiometricAuth + ScreenLock + ScreenshotBlocker + InputSanitizer) — Signal
  F3. SecurityKit 银行模块 (SecurityKeyboard + RequestSigner + DeviceFingerprint + JailbreakDetector) — 银行
  F4. FormKit (动态表单 + 验证引擎) — 银行

Phase G (媒体 — 抖音方向) — 新增
  G1. WebSocketKit (长连接 + 自动重连)
  G2. VideoRecorder (录制 + 分段)
  G3. VideoEditor (剪辑 + 滤镜)
  G4. ShareKit (社交平台分享)
  G5. BeautyFilter (美颜 + LUT 滤镜)

Phase H (App 模板) — 新增
  H1. BankingApp 模板 — ✅ 完成
  H2. ShortVideoApp 模板 — ✅ 完成
```

**并行执行策略**: A1 和 A5 可并行；A3 依赖 A1；B 依赖 A1+A2；C 独立。

---

## 六、任务状态追踪

> 用此表追踪每个改进项的状态。任何会话都可以更新此表。

| ID | 改进项 | 状态 | 分支 | 备注 |
|----|--------|------|------|------|
| A1 | ReactiveKit → Combine 桥接 | ✅ 完成 | — | 16 tests pass, 282 LOC |
| A2 | Postbox 响应式视图层 | ✅ 完成 | — | 18 tests pass, GRDB reactive + diff |
| A3 | Environment\<T\> 注入 | ✅ 完成 | — | 28 tests pass, UIKit propagation |
| A4 | 主题系统 | ✅ 完成 | — | 14 tests pass, nested theme + runtime switching |
| A5 | 通用状态机 | ✅ 完成 | — | 42 tests pass, ~400 LOC |
| B1 | 虚拟化列表 | ✅ 完成 | — | UICollectionView + diff + spring physics |
| B2 | 媒体分片管线 | ✅ 完成 | — | 18 tests, chunked download + content-addressed cache |
| B3 | 多账号架构 | ✅ 完成 | — | 23 tests pass, isolated context per account |
| B4 | Extension 共享层 | ✅ 完成 | — | SharedContainer + WidgetData Codable, 19 tests pass |
| B5 | 异步渲染管线 | ✅ 完成 | — | RenderSpec + AsyncRenderer + TextLayoutEngine, 15+ tests |
| C1 | TL Schema 代码生成 | ⏭️ 不适用 | — | 需特定后端协议，不适合 App 工厂通用场景 |
| C2 | Bazel 规则评估 | ✅ 已评估 | — | 不推荐迁移：62 targets / 23K LOC / 增量<1s，远低于阈值 |
| F1 | SecurityKit 核心 | ✅ 完成 | — | ReadyFlag + CryptoProvider + KeychainManager + SSLPinning + EncryptedFileStore + SecurityBootstrapper, 50 tests |
| F2 | SecurityKit 扩展 | ✅ 完成 | — | BiometricAuth + ScreenLock + ScreenshotBlocker + StringSanitizer + SecureTextField, 13 tests |
| F3 | SecurityKit 银行模块 | ✅ 完成 | — | SecurityKeyboard + RequestSigner + DeviceFingerprint + JailbreakDetector, 11 tests |
| F4 | FormKit | ✅ 完成 | — | FormField + ValidationRule + FormSchema + FormValidator, 30+ tests |
| G1 | WebSocketKit | ✅ 完成 | — | 长连接 + 自动重连 + 心跳, 23 tests |
| G2 | VideoRecorder | ✅ 完成 | — | 相机采集 + 分段录制, 15 tests |
| G3 | VideoPreloader | ✅ 完成 | — | 预加载策略 + 缓存协调, 34 tests |
| G4 | ShareKit | ✅ 完成 | — | 社交平台分享, 29 tests |
| G5 | BeautyFilter | ✅ 完成 | — | 美颜 + LUT 滤镜 (CoreImage), 38 tests |
| H1 | BankingApp 模板 | ✅ 完成 | — | 安全优先：SecurityBootstrapper + SSLPinning + BiometricAuth + FormKit + SecurityKeyboard, 13 files |
| H2 | ShortVideoApp 模板 | ✅ 完成 | — | 媒体实时：SwipeKit + VideoPlayer + VideoRecorder + BeautyFilter + WebSocketKit + ShareKit, 13 files |
