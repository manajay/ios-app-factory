# Signal iOS 架构研究

## 项目概览

| 维度 | 信息 |
|------|------|
| **GitHub** | signalapp/Signal-iOS |
| **Stars** | ~11k |
| **定位** | 端到端加密通信应用 |
| **技术栈** | UIKit + Swift/ObjC 混合 |

## 架构模式

**协议导向 DI + Service Layer**

- 从 ObjC 单例逐步迁移到协议注入
- 环境单例（`MockSSKEnvironment`）作为过渡方案
- 目标方向：显式构造器注入 + Swift Concurrency

## 模块结构

- `Signal` — 主 App target
- `SignalServiceKit` — 核心服务层（网络、加密、数据库）
- 共享 Scheme 支持测试覆盖

## 核心技术选型

| 领域 | 选型 |
|------|------|
| **UI** | UIKit |
| **网络** | 自研 NetworkManager + 审查规避 |
| **数据库** | 加密 SQLite（GRDB） |
| **并发** | GCD + Actor + TaskQueue 混合 |
| **响应式** | PromiseKit（逐步迁移到 async/await）|
| **测试** | XCTest + Swift Testing（新代码）|

## 关键设计亮点

### 🔐 安全至上架构
- 加密数据库 + 加密附件存储
- Sealed Sender 机制
- 内置审查规避（censorship circumvention）

**深度安全分析**: 详见 `docs/security-capability-design.md`

| 安全领域 | 实现方式 | 借鉴价值 |
|---------|---------|---------|
| 数据库加密 | SQLCipher + 48字节随机Key (无KDF) → Keychain | ⭐⭐⭐ 分层加密 |
| 附件加密 | AES-256-CBC + HMAC-SHA256, 每文件64字节独立密钥 | ⭐⭐⭐ 层叠防御 |
| TLS | SecTrustSetAnchorCertificates 信任锚替换 + SPKI拒绝名单 | ⭐⭐⭐ 优于传统pinning |
| 防截屏 | iOS 27+ UITextField.isSecureTextEntry hack | ⭐⭐⭐ 巧妙利用系统机制 |
| 启动安全 | ReadyFlag 线程安全回调队列 + 严格初始化顺序 | ⭐⭐⭐ 防watchdog kill |
| 输入净化 | StringSanitizer (grapheme cluster ≤ 16) | ⭐⭐ 防zalgo攻击 |
| 生物识别 | LAContext + 禁用复用 (reuseDuration=0) | ⭐⭐ 安全实践 |
| 密钥管理 | 48字节随机数, AfterFirstUnlockThisDeviceOnly | ⭐⭐ 简单有效 |
| 域名前置 | Google/Fastly CDN 域名前置 (审查规避) | ⭐ 特殊场景 |
| 越狱检测 | ❌ 不做 | — Signal 策略选择 |
| 安全键盘 | ❌ 不做 (用系统安全输入) | — Signal 策略选择 |
| 反调试 | ❌ 不做 | — Signal 策略选择 |

### 🚀 启动生命周期管理
- `AppReadiness` 机制
- 延迟加载分散启动负载，避免启动卡顿
- ReadyFlag: 线程安全一次性回调队列, 25ms 异步间隔防watchdog
- 严格安全初始化顺序: Keychain → 传输清理 → DB密钥 → DB打开 → Schema迁移 → 服务构建

### 🔗 协议边界清晰
- `NetworkManagerProtocol`
- `OWSURLSessionProtocol`
- Store 协议用于 libsignal
- 干净的接缝，便于测试和替换

### 📦 通知扩展（NSE）复用
- NSE 复用核心消息/数据库/附件 machinery
- 显式处理进程边界

### ⚙️ 持久工作队列
- 清晰的语义
- 事务性完成
- 重试机制

### 📊 测试策略
- 基类 `SSKBaseTest` / `SignalBaseTest`
- Mock 环境激活
- 内存 DB 支持
- 集成测试：假客户端消息处理、备份归档

## 对 App 工厂的启发

| 可复用思路 | 应用场景 |
|-----------|---------|
| 协议导向 Service 边界 | 网络层、存储层抽象 |
| 启动生命周期管理（延迟加载）| App 启动性能优化 |
| 持久工作队列 + 事务重试 | 离线任务、消息发送 |
| 加密存储方案 | 敏感数据保护 |
| NSE 复用核心逻辑 | 通知扩展开发 |

## 注意事项

代码库中明确标注：
- 环境单例是演进工具，不是目标
- PromiseKit 兼容层同上
- 优先方向是显式构造器注入 + Swift Concurrency

## 深入研究

关键入口：
- `SignalServiceKit` — 核心服务层
- `AppReadiness` — 启动管理
- 协议定义文件 — 理解边界设计
