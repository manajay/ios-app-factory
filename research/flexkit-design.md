# FlexKit - 企业级多端动态化框架设计文档

> **版本**: v0.1 (设计阶段)  
> **创建时间**: 2026-12-26  
> **状态**: 需求与设计基线，待开源仓库参考后迭代  
> **负责人**: 工程师（架构设计）

---

## 一、背景与动机

### 1.1 问题

当前 iOS/Android/鸿蒙三端开发存在以下痛点：

1. **开发效率低**：每次修改都需要 Mac 编译、部署到设备，迭代周期长
2. **热更新受限**：App Store 审核限制，无法快速修复线上问题
3. **多端重复开发**：同一功能需要在三端分别实现，维护成本高
4. **移动端开发体验差**：手机上写代码不现实，但移动端场景又需要快速迭代

### 1.2 目标

构建一个**企业级多端动态化框架 FlexKit**，实现：

1. **App 内开发**：Agent 在 App 内直接开发功能，人只需提需求、看效果
2. **三端统一**：一套代码，iOS/Android/鸿蒙三端运行
3. **热更新能力**：部分模块可动态下发，不需要重新发版
4. **亿级日活稳定性**：扛住大规模用户并发

### 1.3 核心创新

**不是让人在手机上写代码，而是让 Agent 在 App 内开发。**

- 人只需要：提需求 → 看效果 → 提反馈
- Agent 负责：理解需求 → 生成代码 → 执行调试 → 集成部署

这是与现有动态化框架（React Native、Flutter）的本质区别。

---

## 二、定位与演进

### 2.1 定位：方案 C（混合方案）

| 维度 | 说明 |
|---|---|
| **开发阶段** | App 内 IDE，Agent 快速迭代（DEBUG only） |
| **上线后** | 部分模块可动态化（热更新），类似 RN 的模块化 |
| **稳定性要求** | 企业级，扛住亿级日活 |

### 2.2 与 React Native/Flutter 的关系

**初期：互补**
- RN/Flutter 负责"骨架"（导航、布局、核心功能）
- FlexKit 负责"血肉"（活动页、运营页、A/B 测试、快速迭代）

**后期：独立**
- FlexKit 可以开发完整页面（详情页、结算页、个人中心）
- 在一定程度上独立于 RN/Flutter

### 2.3 渐进式演进路径

| 阶段 | 能力 | 场景 | 时间 |
|---|---|---|---|
| **Phase 1** | 局部挂件 | 天气、股票、日历 | 1-2 周 |
| **Phase 2** | 卡片 | 商品、文章、用户 | 2-3 周 |
| **Phase 3** | 简单列表 | 商品列表、消息列表 | 3-4 周 |
| **Phase 4** | 复杂页面 | 详情页、结算页、个人中心 | 4-6 周 |

---

## 三、核心交互范式

### 3.1 传统动态化框架 vs FlexKit

| | React Native/Flutter | FlexKit |
|---|---|---|
| **开发主体** | 人在 Mac 上写代码 | Agent 在 App 内开发 |
| **人的角色** | 开发者 | 需求方 + 验收方 |
| **交互方式** | 手写代码 + 预览 | 提需求 + 看效果 + 提反馈 |
| **开发环境** | Mac + Xcode/Android Studio | App 内 AgentIDE |

### 3.2 FlexKit 交互流程

```
用户："帮我加一个天气挂件，显示温度和天气图标"
  ↓
Agent 在 App 内：
  1. 理解需求（调用 LLM）
  2. 生成代码（WeatherWidget.tsx）
  3. 运行代码（在沙箱中执行）
  4. 渲染预览（实时渲染到预览区）
  ↓
用户看到预览效果
  ↓
用户："图标太小了，温度字体改成白色"
  ↓
Agent 修改代码，重新渲染
  ↓
用户："可以了，保存到首页"
  ↓
Agent 将挂件集成到首页（更新路由/导航，提交代码）
```

### 3.3 用户界面示例

```
┌─────────────────────────────────────────┐
│  🤖 FlexKit Agent                  [×] │
├─────────────────────────────────────────┤
│                                         │
│  ┌───────────────────────────────────┐ │
│  │  用户输入需求                      │ │
│  │  "帮我加一个天气挂件，显示温度     │ │
│  │   和天气图标，支持点击查看详情"    │ │
│  └───────────────────────────────────┘ │
│                                         │
│  [📤 发送]                              │
│                                         │
│  ─────────────────────────────────────  │
│                                         │
│  🤖 Agent 正在工作...                   │
│                                         │
│  ✅ 理解需求                            │
│  ✅ 生成代码 (WeatherWidget.tsx)        │
│  ✅ 运行代码                            │
│  ✅ 渲染预览                            │
│                                         │
│  ┌───────────────────────────────────┐ │
│  │                                   │ │
│  │   ☀️  25°C                        │ │
│  │   晴                              │ │
│  │                                   │ │
│  │   [查看详情]                      │ │
│  │                                   │ │
│  └───────────────────────────────────┘ │
│                                         │
│  [✅ 满意] [🔄 修改] [💾 保存]          │
│                                         │
└─────────────────────────────────────────┘
```

---

## 四、架构设计

### 4.1 分层架构

```
┌─────────────────────────────────────────────────────────┐
│                    Application Layer                     │
│         (业务代码，可动态化，热更新)                      │
└──────────────────────┬──────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────┐
│                    AgentIDE (核心创新)                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  Agent       │  │  Code        │  │  Preview     │  │
│  │  Runtime     │  │  Workspace   │  │  Engine      │  │
│  │              │  │              │  │              │  │
│  │  - 理解需求  │  │  - 代码编辑  │  │  - 实时渲染  │  │
│  │  - 生成代码  │  │  - 文件管理  │  │  - 热重载    │  │
│  │  - 执行代码  │  │  - 版本控制  │  │  - 多设备预览│  │
│  │  - 调试修复  │  │  - 依赖管理  │  │  - 截图对比  │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└──────────────────────┬──────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────┐
│                    FlexKit Runtime                       │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  JS Engine   │  │  Bridge API  │  │  Component   │  │
│  │  (三端各自)  │  │  (统一接口)  │  │  Library     │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└──────────────────────┬──────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────┐
│                    Native Layer                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  Database    │  │  Network     │  │  FileSystem  │  │
│  │  (GRDB/Room) │  │  (Alamofire) │  │  (FileManager│  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└─────────────────────────────────────────────────────────┘
```

### 4.2 核心模块

| 模块 | 职责 | 稳定性要求 |
|---|---|---|
| **AgentIDE** | Agent 运行时、代码工作区、预览引擎 | 高（核心创新） |
| **FlexRuntime** | JS 引擎封装、生命周期管理 | 高（核心） |
| **FlexBridge** | 统一 API 接口、三端实现 | 高（核心） |
| **FlexComponents** | 组件库（挂件、卡片、列表、页面） | 中（可扩展） |
| **FlexUpdater** | 热更新、版本管理、灰度发布 | 高（核心） |
| **FlexMonitor** | 性能监控、错误上报、告警 | 高（核心） |

### 4.3 AgentIDE 详细设计

#### 4.3.1 Agent Runtime（Agent 运行时）

```typescript
class AgentRuntime {
  // 1. 理解用户需求
  async understandRequirement(userInput: string): Promise<Requirement> {
    return await LLM.analyze(userInput, {
      context: await this.getProjectContext()
    });
  }
  
  // 2. 生成代码
  async generateCode(requirement: Requirement): Promise<Code> {
    return await LLM.generateCode(requirement, {
      context: await this.getContext(),
      components: FlexKit.Components.list(),
      bridge: FlexKit.Bridge.getAPI()
    });
  }
  
  // 3. 执行代码（在沙箱中）
  async executeCode(code: Code): Promise<Result> {
    return await this.sandbox.execute(code);
  }
  
  // 4. 调试修复
  async debugAndFix(error: Error, code: Code): Promise<Code> {
    return await LLM.fixCode(error, code);
  }
}
```

#### 4.3.2 Code Workspace（代码工作区）

```typescript
class CodeWorkspace {
  // 文件管理
  async createFile(path: string, content: string): Promise<void>;
  async editFile(path: string, changes: Change[]): Promise<void>;
  async deleteFile(path: string): Promise<void>;
  
  // 版本控制
  async commit(message: string): Promise<Commit>;
  async rollback(commitId: string): Promise<void>;
  async getHistory(): Promise<Commit[]>;
  
  // 依赖管理
  async installDependency(name: string, version: string): Promise<void>;
  async listDependencies(): Promise<Dependency[]>;
}
```

#### 4.3.3 Preview Engine（预览引擎）

```typescript
class PreviewEngine {
  // 热重载（代码修改立即生效）
  async hotReload(code: Code): Promise<void>;
  
  // 多设备预览（同时预览 iOS/Android/鸿蒙）
  async previewOnDevices(code: Code, devices: Device[]): Promise<void>;
  
  // 截图对比（修改前后对比）
  async compareScreenshots(before: string, after: string): Promise<Diff>;
}
```

---

## 五、企业级稳定性设计（亿级日活）

### 5.1 性能优化

#### A. 批量调用（减少桥接开销）

```typescript
// ❌ 低效：100 次桥接
for (let i = 0; i < 100; i++) {
  await FlexKit.Database.query('SELECT * FROM users WHERE id = ?', [i]);
}

// ✅ 高效：1 次桥接
const users = await FlexKit.Database.batchQuery(
  Array.from({length: 100}, (_, i) => ({
    sql: 'SELECT * FROM users WHERE id = ?',
    params: [i]
  }))
);
```

**性能对比**：

| 方案 | 100 次调用 | 1MB 数据传输 | 60fps 滚动 |
|---|---|---|---|
| 原生桥接 | 50ms | 200ms | ❌ 卡顿 |
| 批量调用 | 5ms | 200ms | ❌ 卡顿 |
| 异步队列 | 50ms | 50ms | ✅ 流畅 |
| 共享内存 | 50ms | 10ms | ✅ 流畅 |
| **FlexKit** | **5ms** | **10ms** | **✅ 流畅** |

#### B. 三级缓存（减少重复计算）

```typescript
const user = await FlexKit.Cache.get('user_123', async () => {
  return await FlexKit.Database.query('SELECT * FROM users WHERE id = ?', [123]);
}, {
  memoryTTL: 60,      // 内存缓存 1 分钟
  diskTTL: 3600,      // 磁盘缓存 1 小时
  networkTimeout: 5000 // 网络超时 5 秒
});
```

#### C. 请求优化（减少网络开销）

```typescript
// 请求去重
const user = await FlexKit.Network.deduplicatedGet('/api/user/123');

// 请求合并
const [user1, user2, user3] = await FlexKit.Network.batchGet([
  '/api/user/1',
  '/api/user/2',
  '/api/user/3'
]);

// 请求重试（指数退避）
const data = await FlexKit.Network.getWithRetry('/api/data', {
  maxRetries: 3,
  retryDelay: 1000 // 1s, 2s, 4s
});
```

### 5.2 容错设计

#### A. 多级降级

```typescript
// 动态化 → 本地缓存 → 默认 UI
try {
  const data = await FlexKit.Network.get('/api/data');
  FlexKit.UI.render(<DynamicView data={data} />);
} catch (error) {
  try {
    const cached = await FlexKit.Cache.get('data');
    FlexKit.UI.render(<CachedView data={cached} />);
  } catch (cacheError) {
    FlexKit.UI.render(<DefaultView />);
  }
}
```

#### B. 错误隔离

```typescript
// 错误边界：一个组件崩溃不影响其他组件
<FlexErrorBoundary fallback={<ErrorView />}>
  <DynamicComponent />
</FlexErrorBoundary>
```

#### C. 自动回滚

```typescript
// 新版本启动失败，自动回滚
try {
  await FlexKit.Updater.loadVersion('2.0.0');
} catch (error) {
  console.error('Failed to load new version, rolling back');
  await FlexKit.Updater.loadVersion('1.0.0'); // 回滚到旧版本
  FlexKit.Monitor.reportError(error);
}
```

### 5.3 监控告警

#### A. 性能监控

```typescript
FlexKit.Monitor.enablePerformance({
  metrics: ['render_time', 'js_execution_time', 'bridge_latency'],
  sampleRate: 0.1, // 10% 采样
  uploadInterval: 60 // 每 60 秒上报
});
```

#### B. 错误监控

```typescript
FlexKit.Monitor.enableErrorReporting({
  uploadUrl: 'https://crash.example.com/report',
  sampleRate: 1.0, // 100% 上报
  includeStackTrace: true
});
```

#### C. 业务监控

```typescript
FlexKit.Monitor.trackMetric('order_success_rate', {
  value: successCount / totalCount,
  tags: { platform: 'ios', version: '2.0.0' }
});
```

### 5.4 灰度发布

```typescript
// 多维度灰度
const shouldUseNewVersion = await FlexKit.Updater.shouldUseVersion('2.0.0', {
  userId: '123',
  deviceId: 'abc',
  region: 'CN',
  appVersion: '1.5.0'
});

if (shouldUseNewVersion) {
  await FlexKit.Updater.loadVersion('2.0.0');
} else {
  await FlexKit.Updater.loadVersion('1.0.0');
}
```

**灰度策略**：
- 按用户 ID 灰度（10% → 50% → 100%）
- 按地域灰度（先小城市，后大城市）
- 按设备灰度（先低端设备，后高端设备）
- 白名单/黑名单（内部用户先测试）

---

## 六、技术栈

### 6.1 三端统一 API（TypeScript）

```typescript
// flexkit.d.ts - 三端统一的接口定义
interface FlexKitBridge {
  // 数据库（三端统一 SQL）
  Database: {
    query(sql: string, params?: any[]): Promise<any[]>;
    execute(sql: string, params?: any[]): Promise<void>;
    migrate(schema: MigrationSchema): Promise<void>;
    watch(sql: string, callback: WatchCallback): Disposable;
  };

  // 网络（三端统一 HTTP）
  Network: {
    httpGet(url: string, options?: RequestOptions): Promise<Response>;
    httpPost(url: string, options?: RequestOptions): Promise<Response>;
    websocket(url: string): WebSocket;
  };

  // 文件系统（三端统一路径）
  FileSystem: {
    readFile(path: string): Promise<string>;
    writeFile(path: string, data: string): Promise<void>;
    listDir(path: string): Promise<string[]>;
    watch(path: string, callback: WatchCallback): Disposable;
  };

  // 系统（三端统一）
  System: {
    log(message: string, level?: LogLevel): void;
    sleep(ms: number): Promise<void>;
    getDeviceInfo(): DeviceInfo;
  };

  // UI（三端统一组件）
  UI: {
    render(component: ComponentConfig): void;
    showToast(message: string): void;
    showAlert(title: string, message: string): Promise<boolean>;
    animate(config: AnimationConfig): Promise<void>;
  };
}

declare const FlexKit: FlexKitBridge;
```

### 6.2 三端实现

| 层 | iOS | Android | 鸿蒙 | 说明 |
|---|---|---|---|---|
| **JS Engine** | JavaScriptCore | V8/Hermes | ArkTS Engine | 三端各自原生 |
| **Database** | GRDB (SQLite) | Room (SQLite) | RDB (SQLite) | 三端统一 SQL |
| **Network** | Alamofire | Retrofit/OkHttp | @ohos/net.http | 三端统一 HTTP |
| **FileSystem** | FileManager | Context.filesDir | fileIo | 三端统一路径 |
| **Bridge** | Swift | Kotlin | ArkTS | 三端各自实现 |
| **UI** | SwiftUI | Jetpack Compose | ArkUI | 三端各自实现 |
| **IDE** | Monaco (WebView) | Monaco (WebView) | Monaco (WebView) | 三端统一 |

---

## 七、工作量估算

| Phase | 内容 | 时间 | 人员 |
|---|---|---|---|
| **Phase 1** | FlexRuntime + FlexBridge（iOS） | 3 周 | 1 人 |
| **Phase 2** | FlexRuntime + FlexBridge（Android） | 3 周 | 1 人 |
| **Phase 3** | FlexRuntime + FlexBridge（鸿蒙） | 3 周 | 1 人 |
| **Phase 4** | AgentIDE（Agent Runtime + Workspace） | 4 周 | 2 人 |
| **Phase 5** | FlexComponents（挂件、卡片、列表、页面） | 5 周 | 2 人 |
| **Phase 6** | Preview Engine + 用户交互界面 | 3 周 | 1 人 |
| **Phase 7** | FlexUpdater（热更新、灰度） | 2 周 | 1 人 |
| **Phase 8** | FlexMonitor（监控、告警） | 2 周 | 1 人 |
| **Phase 9** | 性能优化 + 稳定性测试 | 3 周 | 3 人 |
| **总计** | | **28 周（3-4 人）** | |

---

## 八、风险与缓解

| 风险 | 影响 | 缓解措施 |
|---|---|---|
| Agent 生成代码质量差 | 功能不可用 | 沙箱隔离、错误捕获、自动修复 |
| JS 性能差 | 复杂逻辑卡顿 | 批量调用、异步队列、共享内存 |
| 复杂界面卡顿 | 用户体验差 | 虚拟列表、原生渲染、动画优化 |
| 三端 API 不一致 | 开发效率低 | 统一 TypeScript 定义，严格测试 |
| 热更新失败 | 应用崩溃 | 自动回滚、灰度发布、版本管理 |
| 安全风险 | 代码注入攻击 | 签名校验、沙箱隔离、白名单 API |
| 亿级日活压力 | 服务崩溃 | CDN 加速、多地域部署、限流降级 |

---

## 九、与现有基础设施的关系

```
ios-app-factory/
├── Packages/
│   ├── AgentDebugKit/      # 已实现：Mac 端 Agent 检查 App 状态
│   ├── AgentUI/            # 已规划：App 内展示 Agent 工作过程
│   └── FlexKit/            # 新需求：多端动态化框架
│       ├── AgentIDE/       # Agent 运行时 + 代码工作区 + 预览引擎
│       ├── FlexRuntime/    # JS 引擎封装
│       ├── FlexBridge/     # 统一 API 接口
│       ├── FlexComponents/ # 组件库
│       ├── FlexUpdater/    # 热更新
│       └── FlexMonitor/    # 监控告警
```

---

## 十、开源项目参考：Alma

### 10.1 Alma 项目概述

**仓库**：https://github.com/yetone/alma

**定位**：AI Agent 的 GUI 客户端（跨平台：macOS/Windows/Linux/iPhone/Android）

**核心能力**：
- 显示 Claude Code、Codex 等 agent 的对话
- 有自己的 agent，支持 skills、MCP、内置浏览器、本地记忆
- 端到端加密中继（relay-server）

### 10.2 Alma 架构

| 模块 | 技术 | 说明 |
|---|---|---|
| **desktop-native/** | Go + MyGo | GPU 渲染的 React 风格 UI |
| **electron/** | Node.js | REST + WebSocket API, SQLite, AI SDK |
| **ios-native/** | SwiftUI | thin client，通过 relay 连接 Mac |
| **android-native/** | Kotlin + Compose | 同上 |
| **relay-server/** | Cloudflare Workers | 端到端加密中继 |
| **shared/** | TypeScript | 共享 contracts（locales, types, themes） |

### 10.3 核心设计亮点

#### A. Thread State Ledger（严格的状态管理）

Alma 的消息状态管理有 9 条不可违背的规则：

1. **NEVER 直接修改状态**：必须通过 `reconcile()` 方法
2. **快照只能删除有证明的消息**：tombstoned 或请求时间在消息最后写入之后
3. **每个 WebSocket 写入必须标记**：`markLiveWrite(messageId)`
4. **VanishGuard 自动修复违规**：检测并修复状态不一致
5. **广播事件不能重载语义**：区分 `reason: 'reset'` 和普通事件

**对 FlexKit 的启发**：

```typescript
// FlexKit 的 AgentRun Ledger
class AgentRunLedger {
  // 规则 1：NEVER 直接修改 run 状态
  async reconcile(prev: RunState, snapshot: RunState, requestedAt: number): Promise<RunState>;
  
  // 规则 2：每个 Agent 步骤必须标记
  markStepStarted(stepId: string): void;
  markStepCompleted(stepId: string, result: any): void;
  markStepFailed(stepId: string, error: Error): void;
  
  // 规则 3：快照只能删除有证明的步骤
  canRemoveStep(stepId: string): boolean;
  
  // 规则 4：VanishGuard 自动修复违规
  static check(runState: RunState): void;
}
```

#### B. Relay 机制（端到端加密中继）

Alma 的 relay-server 做端到端加密中继，连接手机和桌面：

```
手机（thin client） → relay-server → Mac（Agent 运行）
```

**优势**：
- 手机不需要运行 JS 引擎（节省资源）
- Agent 可以在云端运行（更强大）
- 端到端加密（安全）

**对 FlexKit 的启发**：

FlexKit 可以采用类似架构：

```typescript
// 手机只是客户端（thin client）
class FlexKitClient {
  async connect(relayUrl: string) {
    this.tunnel = await RelayTunnel.connect(relayUrl);
  }
  
  async sendRequirement(requirement: string) {
    // 发送到云端 Agent
    await this.tunnel.send({ type: 'requirement', content: requirement });
  }
  
  async onCodeGenerated(callback: (code: string) => void) {
    // 接收 Agent 生成的代码
    this.tunnel.on('code', callback);
  }
  
  async onPreviewReady(callback: (preview: Preview) => void) {
    // 接收预览
    this.tunnel.on('preview', callback);
  }
}
```

**两种模式**：
1. **本地模式**：Agent 在设备本地运行（DEBUG only）
2. **云端模式**：Agent 在云端运行，设备只是客户端（可上线）

#### C. shared/ contracts（共享契约）

Alma 的 `shared/` 目录存放所有共享的 contracts：

```
shared/
├── components/generative-ui/  # Agent 生成的 UI 组件
├── lib/                       # 共享库（threadStateLedger.ts）
├── locales/                   # 多语言（en.json, zh.json）
├── themes/base46/             # 主题
└── types/                     # TypeScript 类型定义
```

**对 FlexKit 的启发**：

```
flexkit/
├── shared/
│   ├── types/              # TypeScript API 定义
│   │   ├── bridge.d.ts     # FlexBridge API
│   │   ├── components.d.ts # 组件规范
│   │   └── agent.d.ts      # Agent 接口
│   ├── locales/            # 多语言
│   │   ├── en.json
│   │   └── zh.json
│   ├── themes/             # 主题
│   │   ├── light.json
│   │   └── dark.json
│   └── specs/              # 规范
│       ├── agent-run-ledger.spec.ts
│       └── component-registry.spec.ts
├── ios-native/             # iOS 实现
├── android-native/         # Android 实现
├── harmonyos-native/       # 鸿蒙实现
└── agent-runtime/          # Agent 运行时（云端/本地）
```

#### D. Generative UI（Agent 生成 UI）

Alma 有 `shared/components/generative-ui/`，Agent 可以生成 UI 组件：

```typescript
// Agent 生成的 UI 组件
interface GenerativeComponent {
  type: 'form' | 'button' | 'chart' | 'list';
  props: Record<string, any>;
  actions: Record<string, Action>;
}

// Agent 生成代码
const code = await agent.generate(`
  <Form onSubmit={handleSubmit}>
    <Input name="email" label="邮箱" />
    <Input name="password" label="密码" type="password" />
    <Button type="submit">登录</Button>
  </Form>
`);

// 三端渲染
<FlexKitRenderer component={code} />
```

#### E. Skill-first 架构

Alma 强调所有功能通过 skills 实现，不依赖内置工具：

> "Alma must be skill-first architecture! Never depend on or add any built-in tools — this is how it evolves itself."

**对 FlexKit 的启发**：

```typescript
// 所有能力通过 skills 实现
class FlexKitSkills {
  // Agent 通过 skill 调用能力
  async callSkill(skillName: string, params: any): Promise<any> {
    const skill = this.registry.get(skillName);
    return await skill.execute(params);
  }
}

// 示例 skills
const skills = {
  'database.query': async (params) => { /* ... */ },
  'network.httpGet': async (params) => { /* ... */ },
  'ui.showToast': async (params) => { /* ... */ },
  'agent.generateCode': async (params) => { /* ... */ },
};
```

### 10.4 FlexKit 架构调整（基于 Alma 启发）

#### 新增：Relay 模式（云端 Agent）

```
┌─────────────────────────────────────────────────────────┐
│                    FlexKit Client (三端)                 │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  UI Layer    │  │  Preview     │  │  User Input  │  │
│  │  (SwiftUI/   │  │  Engine      │  │  (需求输入)  │  │
│  │  Compose/    │  │              │  │              │  │
│  │  ArkUI)      │  │              │  │              │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└──────────────────────┬──────────────────────────────────┘
                       │ Relay Tunnel (E2E 加密)
                       ▼
┌─────────────────────────────────────────────────────────┐
│                    Relay Server                          │
│  - 端到端加密中继                                        │
│  - 消息路由                                              │
│  - 设备管理                                              │
└──────────────────────┬──────────────────────────────────┘
                       │
        ┌──────────────┼──────────────┐
        ▼              ▼              ▼
   ┌────────┐    ┌────────┐    ┌────────┐
   │ Agent  │    │ Agent  │    │ Agent  │
   │Runtime │    │Runtime │    │Runtime │
   │(Mac)   │    │(Cloud) │    │(Local) │
   └────────┘    └────────┘    └────────┘
```

**两种模式**：
1. **本地模式**：Agent 在设备本地运行（DEBUG only，快速迭代）
2. **云端模式**：Agent 在云端运行，设备只是客户端（可上线，节省资源）

#### 新增：AgentRun Ledger（严格状态管理）

```typescript
class AgentRunLedger {
  private runs: Map<string, RunState> = new Map();
  private liveWrites: Map<string, number> = new Map();
  private tombstones: Set<string> = new Set();
  
  // 规则 1：NEVER 直接修改状态
  async reconcile(runId: string, snapshot: RunState, requestedAt: number): Promise<RunState> {
    const prev = this.runs.get(runId);
    if (!prev) return snapshot;
    
    // 规则 2：快照只能删除有证明的步骤
    const validatedSteps = snapshot.steps.filter(step => {
      if (prev.steps.find(s => s.id === step.id)) return true;
      if (this.tombstones.has(step.id)) return true;
      const lastWrite = this.liveWrites.get(step.id) || 0;
      return requestedAt > lastWrite;
    });
    
    return { ...snapshot, steps: validatedSteps };
  }
  
  // 规则 3：每个步骤必须标记
  markStepStarted(runId: string, stepId: string): void {
    this.liveWrites.set(stepId, Date.now());
  }
  
  markStepCompleted(runId: string, stepId: string, result: any): void {
    this.liveWrites.set(stepId, Date.now());
  }
  
  markStepFailed(runId: string, stepId: string, error: Error): void {
    this.liveWrites.set(stepId, Date.now());
  }
  
  // 规则 4：VanishGuard 自动修复
  static check(runState: RunState): void {
    // 检测状态不一致，自动修复
    if (runState.steps.length === 0 && runState.status === 'running') {
      console.error('VanishGuard: run is running but has no steps');
      // 自动修复...
    }
  }
}
```

#### 新增：Skill-first 架构

```typescript
// 所有能力通过 skills 实现
class FlexKitSkillRegistry {
  private skills: Map<string, Skill> = new Map();
  
  register(skill: Skill): void {
    this.skills.set(skill.name, skill);
  }
  
  async callSkill(skillName: string, params: any): Promise<any> {
    const skill = this.skills.get(skillName);
    if (!skill) throw new Error(`Skill not found: ${skillName}`);
    return await skill.execute(params);
  }
}

// 示例 skills
const databaseSkill: Skill = {
  name: 'database.query',
  execute: async (params: { sql: string, params?: any[] }) => {
    return await FlexKit.Database.query(params.sql, params.params);
  }
};

const networkSkill: Skill = {
  name: 'network.httpGet',
  execute: async (params: { url: string }) => {
    return await FlexKit.Network.httpGet(params.url);
  }
};

const agentSkill: Skill = {
  name: 'agent.generateCode',
  execute: async (params: { requirement: string }) => {
    return await AgentRuntime.generateCode(params.requirement);
  }
};
```

### 10.5 工作量调整

基于 Alma 的启发，FlexKit 需要新增：

| Phase | 内容 | 时间 | 说明 |
|---|---|---|---|
| **Phase 10** | Relay Server（端到端加密中继） | 2 周 | 参考 Alma relay-server |
| **Phase 11** | AgentRun Ledger（严格状态管理） | 1 周 | 参考 Alma threadStateLedger |
| **Phase 12** | Skill Registry（skill-first 架构） | 1 周 | 参考 Alma skill-first |
| **总计** | | **+4 周** | |

**总工作量**：28 周 → 32 周（3-4 人）

---

## 十一、下一步

1. **收集更多开源仓库参考**：继续学习其他动态化框架
2. **细化技术方案**：根据参考仓库调整架构设计
3. **先实现 iOS 端**：3 周验证核心能力（FlexRuntime + FlexBridge）
4. **验证 AgentIDE**：验证 Agent 在 App 内开发的可行性
5. **实现 Relay 模式**：验证云端 Agent 的可行性
6. **扩展到三端**：验证后并行开发 Android 和鸿蒙

---

## 附录 A：命名讨论

最终选择 **FlexKit**：
- "Flex" 突出灵活性（开发灵活 + 运行时动态）
- "Kit" 突出工具包属性
- 像一个成熟的动态化框架

其他候选：
- DynamicKit（太直接）
- LiveDev（偏开发工具）
- CodeFlow（太通用）
- AppForge（不够技术化）

---

## 附录 B：竞品参考

| 产品 | 方案 | 多端 | 动态化 | Agent 开发 |
|---|---|---|---|---|
| **React Native** | JS + Native Bridge | iOS/Android/鸿蒙（社区） | ✅ | ❌ |
| **Flutter** | Dart AOT | iOS/Android/鸿蒙 | ❌ | ❌ |
| **Expo** | React Native + 热更新 | iOS/Android | ✅ | ❌ |
| **FlexKit** | JS/TS + 三端 Bridge | iOS/Android/鸿蒙 | ✅ | ✅（核心创新） |

---

**文档结束**
