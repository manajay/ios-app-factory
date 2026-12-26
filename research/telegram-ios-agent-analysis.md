# Telegram-iOS Agent/AI 能力深度分析

> 研究日期：2026-12-26
> 来源：https://github.com/TelegramMessenger/Telegram-iOS（开源 Swift 源码）
> 分析目标：评估对 ios-app-factory / AgentDebugKit 的吸收价值

## 一、核心发现：Telegram 的 "Agent" 系统

Telegram-iOS 源码中存在一套完整的 **AI Agent 集成架构**，这不是传统的 Telegram Bot API 客户端代码，而是一套全新的 **多 Provider AI 模型接入系统**，允许用户在 Telegram 聊天中直接使用自己的 AI API Key（OpenAI、Anthropic、Google、OpenRouter 等）与 AI 对话。

### 1.1 架构总览

```
┌─────────────────────────────────────────────────────────────┐
│                    Telegram Server (MTProto)                 │
│  agent.getProviders / agent.getSettings / agent.connect     │
│  agent.disconnect / agent.setModel / agent.setEffort        │
│  agent.getModels                                            │
│  agent_bot_ids (appConfig) → 标记哪些 bot 是 Agent Bot      │
└────────────────────────────┬────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────┐
│                  TelegramCore (数据层)                       │
│                                                             │
│  TelegramEngine.Agent                                       │
│  ├── providers()        → [EngineAgentProvider]             │
│  ├── settings()         → EngineAgentSettings               │
│  ├── connect(provider, key)                                 │
│  ├── disconnect(provider)                                   │
│  ├── setActiveProvider(provider)                            │
│  ├── setModel(model)                                        │
│  ├── setEffort(effort)                                      │
│  ├── cachedSettings()   → Signal<EngineAgentSettings?>      │
│  └── settingsContext()  → AgentSettingsContext              │
│                                                             │
│  AgentSettingsContext (响应式状态管理)                        │
│  ├── state: Signal<State>  (settings + providers + failed)  │
│  ├── reload()                                               │
│  ├── models(provider, query, offset, limit)                 │
│  └── 通过 Postbox 缓存 + 跨 session 同步                    │
└────────────────────────────┬────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────┐
│                  TelegramUI (展示层)                         │
│                                                             │
│  AgentConnectScreen (980 行)                                │
│  ├── ProviderListPageComponent — 选择 AI Provider           │
│  ├── ApiKeyPageComponent — 输入 API Key                     │
│  └── 连接成功 → UndoOverlay 提示                            │
│                                                             │
│  AgentComposer (聊天输入面板集成)                             │
│  ├── AgentComposerToolbarView — 底部 chip 显示模型+effort   │
│  ├── AgentComposerModelPicker — 可搜索模型列表（分页加载）   │
│  ├── AgentComposerModelItem — 模型行（名称+描述+勾选）      │
│  ├── AgentComposerEffortSlider — 4 档 effort 滑块          │
│  └── AgentComposerContourGlow — 轮廓光效动画               │
│                                                             │
│  PeerInfoScreen Agent                                       │
│  ├── PeerInfoScreenAgentActions — 打开连接/切换 Provider    │
│  └── PeerInfoScreenAgentProviderItem — 已连接 Provider 行   │
│                                                             │
│  ChatAgentChat — 判断是否为 Agent 聊天                      │
│  AgentProviderIconComponent — Provider 品牌图标             │
└─────────────────────────────────────────────────────────────┘
```

## 二、数据模型详解

### 2.1 EngineAgentProvider（AI 服务商）

```swift
public struct EngineAgentProvider: Codable, Equatable {
    public let id: String           // "openai", "anthropic", "openrouter" 等
    public let title: String        // 显示名称
    public let vendor: String       // 厂商标识
    public let keyUrl: String       // 获取 API Key 的 URL
    public let modelsSearchable: Bool  // 是否支持模型搜索
    public let iconEmojiId: Int64?  // 自定义 emoji 图标
}
```

**已知 Provider 品牌色：**
| Provider | 品牌色 |
|----------|--------|
| Anthropic/Claude | `#d97757` |
| OpenAI/ChatGPT | `#1c1c1e` |
| OpenRouter | `#6467f2` |
| Google/Gemini | `#4285f4` |
| xAI/Grok | `#2c2c2e` |
| DeepSeek | `#4d6bfe` |
| Mistral | `#fa520f` |

### 2.2 EngineAgentModel（AI 模型）

```swift
public struct EngineAgentModel: Equatable {
    public let id: String           // "gpt-4o", "claude-sonnet-4-5" 等
    public let name: String         // 显示名称
    public let description: String? // 模型描述
    public let iconEmojiId: Int64?  // 模型图标
    public let effortSupported: Bool // 是否支持 effort 调节
}
```

支持分页加载（`EngineAgentModelsPage` + `nextOffset`），服务端搜索。

### 2.3 EngineAgentEffort（推理力度）

```swift
public enum EngineAgentEffort: String, CaseIterable {
    case fast    // 快速
    case medium  // 中等
    case expert  // 专家
    case ultra   // 极限（触发特殊视觉效果）
}
```

这是一个独特的设计：**用户可以在聊天中实时调节 AI 的推理深度**，从快速回答到深度推理。

### 2.4 EngineAgentSettings（账户级设置）

```swift
public struct EngineAgentSettings: Codable, Equatable {
    public let keys: [EngineAgentProviderKey]  // 已连接的 Provider + Key 后4位
    public let activeProvider: String?          // 当前激活的 Provider
    public let model: String?                   // 当前模型 ID
    public let modelName: String?               // 当前模型名称
    public var effort: EngineAgentEffort?       // 当前 effort
    public var effortSupported: Bool            // 当前模型是否支持 effort
}
```

**关键设计：设置是账户级的**，跨设备同步，通过 MTProto 的 `updateAgentSettings` 实时推送。

## 三、API 协议（MTProto agent.* 命名空间）

| 方法 | 功能 | 敏感字段 |
|------|------|----------|
| `agent.getProviders(hash)` | 获取 Provider 列表（支持 hash 缓存） | 无 |
| `agent.getSettings()` | 获取当前设置 | 无 |
| `agent.connect(provider, key)` | 连接 Provider（提交 API Key） | **key**（标记为敏感） |
| `agent.disconnect(provider)` | 断开 Provider | 无 |
| `agent.setActiveProvider(provider)` | 切换激活的 Provider | 无 |
| `agent.setModel(model)` | 设置模型 | 无 |
| `agent.setEffort(effort)` | 设置推理力度 | 无 |
| `agent.getModels(provider, query, offset, limit)` | 分页获取模型列表 | 无 |

**编译开关：** 整个 Agent API 受 `TELEGRAM_AGENT_API` 编译宏控制，关闭时所有请求返回 `.notAvailable`，不发送任何网络请求。

## 四、UI 架构亮点

### 4.1 Agent Composer（聊天输入面板）

Agent 聊天使用完全不同的输入面板布局：

- **折叠态**：只显示 attachment 按钮 + 模型/effort chip（"Opus 5.5 Max"）
- **展开态**：完整文本输入 + 底部工具栏
- **chip 点击**：弹出模型选择菜单（带搜索、分页）
- **effort 滑块**：4 档可调，带粒子动画效果

### 4.2 ContourGlow 轮廓光效

`AgentComposerContourGlowView` 是一个极其精致的视觉效果组件：

- 沿输入框轮廓流动的光效（类似听写功能的边缘光）
- 由 "Glint" 粒子组成：白色核心 + 柔和光晕 + 尾迹
- Ultra effort 时触发：整个菜单边缘流光 + 输入框涟漪
- 使用 `CAEmitterLayer` + `CAShapeLayer` + 自定义精灵图
- 性能优化：不可见时停止渲染（`isHidden` 时不消耗每帧成本）

### 4.3 Effort Slider 粒子系统

- 5 个颜色档位：蓝 → 紫 → 粉，随 effort 升高变暖
- Ultra 时：极光效果 + 粒子向旋钮流动 + 光旋入旋钮（黑洞效果）
- 使用 `CAEmitterCell` 配置：dustImage / sandImage / streakImage

### 4.4 Bubble-Free Mode（无气泡模式）

Agent 聊天强制使用无气泡模式：
- 硬编码 bot ID `8597026276` 始终触发
- 服务端 `agent_bot_ids` 配置动态标记
- 消息以全屏流式布局显示（类似 ChatGPT 的对话界面）
- 发送消息后键盘收起，消息置顶，AI 回答在下方流式呈现

## 五、状态管理架构

### 5.1 AgentSettingsContext（响应式状态）

```
AgentSettingsContext
├── state: Signal<State>  ← PostboxView (缓存) + loadFailed
├── reload()              → agent.getSettings + agent.getProviders
├── settingsUpdates       ← AccountStateEventHub.agentSettingsUpdatesPipe
│                           (其他 session 的变更实时推送)
└── 写入路径：每次变更 → Postbox cache + 服务端
```

**关键设计模式：**
1. **乐观缓存**：Postbox 本地缓存，秒开
2. **跨 session 同步**：`updateAgentSettings` 事件驱动
3. **冲突解决**：请求前读取当前缓存，如果服务端返回前已被其他 session 更新，保留较新的
4. **Provider 列表 hash 缓存**：避免重复下载未变更的列表

### 5.2 错误模型

```swift
public enum EngineAgentError: Error, Equatable {
    case notAvailable      // 编译开关关闭或服务不可用
    case keyInvalid        // API Key 无效
    case keyMissing        // 未提供 Key
    case providerUnavailable // Provider 暂时不可用
    case providerInvalid   // Provider 不存在
    case modelInvalid      // 模型不存在
    case effortInvalid     // effort 值不支持
    case generic           // 其他错误
}
```

## 六、Bot 平台能力（非 Agent 部分）

### 6.1 BotWebView（Mini App 平台）

- 1534 行核心代码
- 支持 full-size / inline / settings 三种来源
- 主题参数传递（themeParams）
- 平台标识（ios/macos）

### 6.2 AttachMenu Bots

- Bot 可以注册到附件菜单
- 支持多种图标格式（静态/动画，iOS/macOS 分别配置）
- peerTypes 控制 bot 出现的场景

### 6.3 BotPayments（Stars 支付）

- 完整的支付流程 UI（35+ 文件）
- 支持小费、 shipping、原生卡输入
- 货币格式化

### 6.4 ChatTranslation（实时翻译）

- 使用 Apple `NaturalLanguage` 框架
- 支持翻译状态持久化（baseLang/fromLang/toLang）
- 非 LLM 驱动，是设备端翻译

## 七、对 ios-app-factory 的吸收价值评估

### 7.1 高价值（建议直接吸收）

| 能力 | 价值 | 吸收难度 | 建议 |
|------|------|----------|------|
| **多 Provider 模型管理** | ⭐⭐⭐⭐⭐ | 中 | AgentDebugKit 可增加 Provider/Model 管理层，支持切换不同 LLM 后端 |
| **Effort 分级系统** | ⭐⭐⭐⭐ | 低 | 为调试 Agent 添加推理力度调节（fast/medium/expert/ultra） |
| **响应式设置缓存** | ⭐⭐⭐⭐ | 中 | Postbox 式的本地缓存 + 跨设备同步模式 |
| **Provider 品牌系统** | ⭐⭐⭐ | 低 | 为不同 AI Provider 定义品牌色和图标 |
| **编译开关模式** | ⭐⭐⭐⭐ | 低 | `TELEGRAM_AGENT_API` 式的 feature flag，控制 AI 功能的开关 |

### 7.2 中等价值（可参考设计）

| 能力 | 价值 | 说明 |
|------|------|------|
| **ContourGlow 光效** | ⭐⭐⭐ | 极其精致的视觉效果，但实现复杂（500+ 行 Core Animation），可作为高端 UI 参考 |
| **Effort Slider 粒子** | ⭐⭐⭐ | 粒子系统 + 颜色渐变的设计思路可用于 Agent 交互反馈 |
| **Bubble-Free Mode** | ⭐⭐⭐ | Agent 聊天的无气泡流式布局，可参考用于 Agent 对话界面 |
| **模型分页搜索** | ⭐⭐⭐ | OpenRouter 式的大量模型分页 + 服务端搜索 |
| **API Key 安全连接流程** | ⭐⭐⭐ | Key 字段标记为敏感、连接验证、后4位显示 |

### 7.3 低价值（不建议吸收）

| 能力 | 原因 |
|------|------|
| BotWebView | 与 AgentDebugKit 定位不同，是 Telegram Mini App 平台 |
| BotPayments | Telegram Stars 支付，与调试工具无关 |
| AttachMenu Bots | Telegram 特有的 bot 发现机制 |
| ChatTranslation | 使用 Apple NaturalLanguage，非 LLM 方案 |

### 7.4 具体吸收建议

#### 建议 1：为 AgentDebugKit 添加 Provider 抽象层

```swift
// 参考 Telegram 的 EngineAgentProvider 设计
public struct AIProvider: Codable, Identifiable {
    public let id: String
    public let name: String
    public let vendor: String
    public let keyURL: URL
    public let brandColor: UIColor
    public let modelsSearchable: Bool
}

// 参考 EngineAgentModel
public struct AIModel: Codable, Identifiable {
    public let id: String
    public let name: String
    public let description: String?
    public let effortSupported: Bool
}
```

#### 建议 2：添加 Effort 分级

```swift
// 参考 EngineAgentEffort
public enum ReasoningEffort: String, CaseIterable {
    case fast = "fast"      // 快速响应，适合简单查询
    case medium = "medium"  // 平衡
    case expert = "expert"  // 深度分析
    case ultra = "ultra"    // 最大推理，触发高级视觉反馈
}
```

#### 建议 3：响应式设置管理

参考 `AgentSettingsContext` 的设计：
- 本地缓存（UserDefaults / SQLite）
- Signal/Combine 驱动的响应式更新
- 乐观更新 + 冲突解决

#### 建议 4：Agent 聊天 UI 模式

参考 Bubble-Free Mode：
- Agent 对话使用流式布局（无气泡）
- 消息置顶 + 回答流式呈现
- 输入面板折叠/展开两种状态

## 八、代码规模统计

| 模块 | 文件数 | 代码行数 | 说明 |
|------|--------|----------|------|
| TelegramEngine.Agent | 1 | 472 | 核心数据层 |
| AgentConnectScreen | 2 | ~1100 | 连接 UI |
| AgentComposer 系列 | 5 | ~2400 | 聊天输入面板集成 |
| PeerInfo Agent | 2 | ~320 | Profile 页集成 |
| ChatAgentChat | 1 | 16 | Agent 聊天判定 |
| AgentProviderIcon | 1 | ~120 | 品牌图标 |
| ChatTextInputPanelNode (agent 部分) | - | ~2500 | 输入面板 agent 集成 |
| **合计** | **~12** | **~4500** | 纯 Agent 相关代码 |

## 九、关键设计决策总结

1. **服务端驱动**：Provider 列表、模型列表、agent_bot_ids 全部由服务端控制，客户端只做展示
2. **API Key 服务端托管**：用户的 API Key 存储在 Telegram 服务端（`agent.connect` 上传），客户端只保留后4位
3. **编译开关**：`TELEGRAM_AGENT_API` 宏控制整个功能的开关，开源版本可以完全关闭
4. **账户级设置**：模型/effort/provider 选择是账户级的，跨设备同步
5. **Bot 即 Agent**：Agent 以 Bot 的形式存在（`agent_bot_ids`），复用 Bot 的消息通道
6. **视觉优先级**：Ultra effort 触发高级视觉效果（光效、粒子），给用户"正在深度思考"的感知

## 十、结论

Telegram-iOS 的 Agent 系统是一套**生产级的多模型 AI 接入架构**，其核心价值在于：

1. **Provider 抽象层**的设计可以直接用于 AgentDebugKit 的多后端支持
2. **Effort 分级**是一个创新的用户体验设计，值得在调试工具中复现
3. **响应式状态管理**（Postbox 缓存 + Signal 驱动）是成熟的 iOS 架构模式
4. **视觉效果系统**（ContourGlow、粒子系统）展示了如何用 Core Animation 打造高端 AI 交互体验

建议优先吸收 Provider 抽象层和 Effort 分级系统，这两项对 AgentDebugKit 的增强最为直接。视觉效果系统可作为后续迭代目标。
