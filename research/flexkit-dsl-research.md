# FlexKit DSL 技术调研报告

> **版本**: v1.0  
> **日期**: 2026-12-26  
> **目标**: 为 FlexKit 动态化框架设计一套类 React DSL，让 Agent（LLM）可以生成组件代码，编译为可下发格式，在 iOS JavaScriptCore 上运行  

---

## 一、DSL 语法设计

### 1.1 设计目标

| 维度 | 要求 |
|---|---|
| **Agent 友好** | LLM 容易生成、不容易出语法错误 |
| **表达力** | 支持组件、props、state、事件、条件/列表渲染 |
| **编译友好** | 可静态分析、tree-shaking、压缩 |
| **三端一致** | iOS/Android/鸿蒙 都能解析 |

### 1.2 推荐语法：类 React JSX（受限子集）

```jsx
// 组件定义
function WeatherCard(props) {
  const [temp, setTemp] = FlexKit.useState(0);

  FlexKit.useEffect(() => {
    FlexKit.Network.httpGet(`/weather/${props.city}`)
      .then(data => setTemp(data.temperature));
  }, [props.city]);

  return (
    <View style={styles.card}>
      <Text style={styles.temp}>{temp}°C</Text>
      <Text style={styles.desc}>{props.weather}</Text>
      {props.showIcon && <Image src={props.iconUrl} style={styles.icon} />}
      <ListView
        data={props.forecast}
        renderItem={(item) => (
          <View style={styles.row}>
            <Text>{item.day}</Text>
            <Text>{item.high}° / {item.low}°</Text>
          </View>
        )}
      />
      <Button title="查看详情" onPress={() => props.onNavigate('detail')} />
    </View>
  );
}

// 样式
const styles = FlexKit.StyleSheet.create({
  card: { padding: 16, backgroundColor: '#fff', borderRadius: 12 },
  temp: { fontSize: 32, fontWeight: 'bold' },
  desc: { fontSize: 14, color: '#666' },
  icon: { width: 48, height: 48 },
  row: { flexDirection: 'row', justifyContent: 'space-between', padding: 8 },
});

// 注册为可下发组件
FlexKit.registerComponent('WeatherCard', WeatherCard);
```

### 1.3 语法子集规范

| 特性 | 支持 | 说明 |
|---|---|---|
| 函数组件 | ✅ | 仅函数组件，不支持 class 组件 |
| Props | ✅ | 通过参数传入 |
| State | ✅ | `FlexKit.useState`（信号式） |
| Effect | ✅ | `FlexKit.useEffect` |
| 条件渲染 | ✅ | `&&`、三元表达式 |
| 列表渲染 | ✅ | `Array.map()` + `<ListView>` |
| 事件绑定 | ✅ | `onPress`、`onChange` 等 |
| 样式 | ✅ | `StyleSheet.create`（类 RN） |
| Fragment | ✅ | `<>...</>` |
| Class 组件 | ❌ | 不支持，减少复杂度 |
| Context | ❌ | 通过 props 传递，简化 |
| Ref | ❌ | Phase 1 不支持 |
| HOC / Render Props | ❌ | 用 hooks 替代 |

### 1.4 内置组件清单（白名单）

Agent 只能使用白名单内的组件，降低生成错误率：

```
布局类: View, ScrollView, ListView, FlatList, StackView
文本类: Text, TextInput
媒体类: Image, Video
交互类: Button, Switch, Slider, CheckBox
反馈类: Toast, Alert, Modal
导航类: Navigator, TabBar
```

---

## 二、编译方案对比

### 2.1 方案 A：JSX → JS（Babel/SWC 编译，运行时直接执行）

**原理**：JSX 通过 Babel 或 SWC 编译为 `React.createElement` 调用（或自动 JSX runtime 的 `_jsx`），运行时在 JavaScriptCore 中执行 JS 代码，通过 Virtual DOM 驱动原生渲染。

```
源码 (.tsx) → Babel/SWC → JS bundle → JSCore 执行 → VDOM diff → Native 渲染
```

**代表项目**：React Native、Doric（爱奇艺）

**优点**：
- 生态最成熟，工具链完善（Babel、SWC、TypeScript）
- LLM 对 JSX 生成质量最高（训练数据最多）
- 支持完整 JS 能力（async/await、闭包、高阶函数）
- 热更新只需替换 JS bundle

**缺点**：
- 需要 VDOM diff，性能有开销
- 运行时较大（React ~40KB gzip，Preact ~3KB gzip）
- JS bundle 体积较大（含 runtime + 业务代码）
- JSCore 无 JIT（iOS 限制），执行速度受限

**包大小估算**：
| 组件 | 大小 (gzip) |
|---|---|
| Preact runtime | ~3 KB |
| FlexKit bridge runtime | ~15 KB |
| 业务组件（典型页面） | ~5-20 KB |
| **合计** | **~25-40 KB** |

### 2.2 方案 B：JSX → JSON（编译成 JSON 配置，运行时解释渲染）

**原理**：JSX 在编译阶段被转换为 JSON 树（中间表示 IR），运行时用轻量解释器读取 JSON 并映射到原生组件。

```
源码 (.tsx) → 编译器 → JSON IR → 下发 → 原生解释器渲染
```

**编译产物示例**：

```json
{
  "type": "View",
  "props": { "style": { "padding": 16, "backgroundColor": "#fff" } },
  "children": [
    { "type": "Text", "props": { "style": { "fontSize": 32 } }, "children": ["{{temp}}°C"] },
    { "type": "Button", "props": { "title": "查看详情", "onPress": "{{onNavigate('detail')}}" } }
  ],
  "bindings": {
    "temp": { "source": "state", "key": "temp" },
    "onNavigate": { "source": "props", "key": "onNavigate" }
  },
  "effects": [
    {
      "trigger": ["props.city"],
      "action": { "type": "httpGet", "url": "/weather/{{props.city}}" },
      "onSuccess": { "type": "setState", "key": "temp", "value": "{{response.temperature}}" }
    }
  ]
}
```

**代表项目**：DinamicX（阿里）、Tangram（阿里）、App8 iOS SDK

**优点**：
- 包体积极小（纯数据，无 JS runtime）
- 加载极快（JSON.parse 比 JS eval 快数倍）
- 安全可控（无图灵完备代码执行，审核风险极低）
- 可静态分析、校验、优化

**缺点**：
- 表达力受限（复杂逻辑难以用 JSON 描述）
- 需要自建表达式引擎（`{{temp > 30 ? '热' : '冷'}}`）
- 调试困难（JSON 不直观）
- LLM 生成深层嵌套 JSON 容易出错（attention 衰减）
- 状态管理和副作用描述笨重

**包大小估算**：
| 组件 | 大小 (gzip) |
|---|---|
| 解释器 runtime | ~10 KB |
| 表达式引擎 | ~5 KB |
| 业务页面 JSON | ~2-8 KB |
| **合计** | **~17-23 KB** |

### 2.3 方案 C：自建 DSL 解释器（运行时解析）

**原理**：设计一套自定义 DSL 语法，在运行时用自研解释器解析执行。

```
源码 (.flex) → 下发 → 解释器 parse → AST → 执行 → 原生渲染
```

**代表项目**：VirtualView（阿里，XML → 二进制）、LuaView（阿里聚划算，Lua）

**优点**：
- 完全可控（语法、语义、安全边界自定义）
- 可以针对移动端做极致优化
- 二进制 DSL 可进一步压缩体积

**缺点**：
- 开发成本极高（语法设计 + 解析器 + 调试工具）
- LLM 对自定义 DSL 没有训练数据，生成质量差
- 生态为零（无编辑器支持、无社区）
- 维护成本高

**包大小估算**：
| 组件 | 大小 (gzip) |
|---|---|
| 解释器 runtime | ~20-50 KB |
| 业务代码 | ~2-5 KB |
| **合计** | **~22-55 KB** |

### 2.4 方案 D：Tagged Template Literals（类似 lit-html）

**原理**：使用 JS 模板字符串语法定义 UI，利用模板字面量的静态字符串缓存特性实现高效更新。

```js
const WeatherCard = (props) => {
  const [temp, setTemp] = FlexKit.useState(0);
  
  return html`
    <view style=${styles.card}>
      <text style=${styles.temp}>${temp}°C</text>
      <text style=${styles.desc}>${props.weather}</text>
      ${props.showIcon ? html`<image src=${props.iconUrl} />` : nothing}
      <button title="查看详情" @press=${() => props.onNavigate('detail')} />
    </view>
  `;
};
```

**代表项目**：lit-html / Lit

**优点**：
- 无需编译步骤（JS 原生语法，JSCore 直接执行）
- 模板字符串天然缓存（相同模板只解析一次）
- 轻量（lit-html ~5KB gzip）
- 细粒度更新（只更新动态部分，无需 VDOM diff）

**缺点**：
- LLM 对 tagged template 的生成质量不如 JSX（训练数据少）
- 不支持 TypeScript 类型检查（模板内部无类型）
- 社区生态小
- 语法不如 JSX 直观（嵌套表达式可读性差）

**包大小估算**：
| 组件 | 大小 (gzip) |
|---|---|
| lit-html-like runtime | ~5 KB |
| FlexKit bridge runtime | ~15 KB |
| 业务组件 | ~3-10 KB |
| **合计** | **~23-30 KB** |

### 2.5 四方案对比总结

| 维度 | A: JSX→JS | B: JSX→JSON | C: 自建 DSL | D: Template Literals |
|---|---|---|---|---|
| **包大小** | 中 (25-40KB) | **小 (17-23KB)** | 中 (22-55KB) | 小 (23-30KB) |
| **加载速度** | 中 | **快** | 慢（需解析） | 快 |
| **LLM 生成质量** | **最高** | 中（嵌套易错） | 最低（无训练数据） | 中低 |
| **表达力** | **最强** | 受限 | 自定义 | 强 |
| **开发成本** | 低（用现有工具） | 中（需写编译器） | **最高** | 低 |
| **调试体验** | 好（source map） | 差 | 差 | 中 |
| **热更新** | ✅ 替换 JS | ✅ 替换 JSON | ✅ 替换 DSL | ✅ 替换 JS |
| **App Store 审核** | 低风险 | **极低风险** | 极低风险 | 低风险 |
| **生态/工具** | **最完善** | 弱 | 无 | 弱 |

---

## 三、动态化下发分析

### 3.1 下发流程

```
编译/打包 → 签名 → CDN 上传 → 客户端检查更新 → 下载 → 校验 → 加载执行
```

### 3.2 各方案下发特性

| 维度 | A: JSX→JS | B: JSX→JSON | C: 自建 DSL | D: Template |
|---|---|---|---|---|
| **下发物** | .js bundle | .json 文件 | .flex 文件 | .js bundle |
| **典型大小** | 25-40 KB | **5-15 KB** | 5-20 KB | 20-30 KB |
| **解析耗时** | ~10-30ms | **~2-5ms** | ~20-50ms | ~5-15ms |
| **首帧渲染** | ~50-100ms | **~20-40ms** | ~80-150ms | ~30-60ms |
| **增量更新** | 需全量替换 | **可 diff 更新** | 可 diff 更新 | 需全量替换 |
| **灰度能力** | ✅ | ✅ | ✅ | ✅ |
| **回滚** | ✅ 版本化 | ✅ 版本化 | ✅ 版本化 | ✅ 版本化 |

### 3.3 关键结论

- **包大小最优**：方案 B（JSON），因为纯数据无运行时
- **加载速度最优**：方案 B（JSON），`JSON.parse` 远快于 JS eval
- **增量更新最优**：方案 B（JSON），JSON 可结构化 diff
- **但表达力受限**：方案 B 难以描述复杂交互逻辑

---

## 四、开源方案调研

### 4.1 Preact

| 维度 | 数据 |
|---|---|
| **定位** | React 的 3KB 替代品 |
| **Runtime 大小** | ~3 KB gzip |
| **API 兼容** | 几乎 100% 兼容 React API |
| **渲染方式** | Virtual DOM + diff |
| **适用性** | ⭐⭐⭐⭐⭐ 可直接嵌入 JSCore 作为渲染层 |

**对 FlexKit 的启发**：
- 可以用 Preact 作为运行时核心，通过 `preact/compat` 兼容 React 生态
- 自定义 renderer（类似 `preact-render-to-native`）将 VDOM 映射到原生组件
- 包大小可控在 3KB（runtime）+ 15KB（bridge）= 18KB

### 4.2 Inferno

| 维度 | 数据 |
|---|---|
| **定位** | 性能优先的 React 替代 |
| **Runtime 大小** | ~9 KB gzip |
| **核心创新** | 位标记 VNode（区分动态/静态 props），O(n) patch |
| **渲染方式** | 优化 VDOM，跳过静态子树 diff |
| **适用性** | ⭐⭐⭐⭐ 性能优于 Preact，但包更大、社区更小 |

**对 FlexKit 的启发**：
- 位标记优化思路可借鉴：编译时标记哪些 props 是动态的，运行时只 diff 动态部分
- 但 Inferno 社区在 2024 年后活跃度下降，不建议直接使用

### 4.3 Solid.js

| 维度 | 数据 |
|---|---|
| **定位** | 无 VDOM 的细粒度响应式框架 |
| **Runtime 大小** | ~7 KB gzip |
| **核心创新** | 编译时 JSX → 原生 DOM 操作 + 信号（Signals） |
| **渲染方式** | 无 VDOM，编译时直接生成 DOM 操作代码 |
| **适用性** | ⭐⭐⭐ 编译产物是原生 DOM 操作，不适合跨端映射 |

**对 FlexKit 的启发**：
- **Signals 模式** 极有价值：`createSignal` / `createEffect` 比 `useState` 更精细
- 编译时优化思路可借鉴：将 JSX 编译为视图指令（类似 Lynx 的模板预编译）
- 但 Solid 的编译产物强绑定 DOM API，不能直接用于原生组件映射

### 4.4 滴滴 Hummer / Tenon

| 维度 | 数据 |
|---|---|
| **定位** | 超轻量跨端动态化框架 |
| **Runtime 大小** | < 1 MB（含 JS 引擎） |
| **架构** | JS 引擎 + 原生渲染（无 VDOM） |
| **JS 引擎** | 支持 JSCore、V8、Hermes、QuickJS |
| **DSL** | Hummer API（命令式）+ Tenon（Vue 兼容） |
| **适用性** | ⭐⭐⭐⭐⭐ 架构与 FlexKit 高度相似 |

**核心设计亮点**：
1. **抛弃 DSL + VDOM**：直接 JS API + 原生组件映射，性能接近原生
2. **引擎直通架构**：类似 RN Fabric，原生对象和 JS 对象相互调动，同步渲染
3. **Yoga 布局引擎**：跨端布局一致性
4. **Hummer Nest**：一站式发布管理平台（CI/CD + 灰度 + 监控）

**对 FlexKit 的启发**：
- Hummer 的"无 VDOM"思路值得借鉴，但 FlexKit 面向 Agent 生成代码，JSX 比命令式 API 更友好
- 引擎直通架构是性能关键——FlexKit 应实现类似的同步渲染通道
- Hummer Nest 的发布管理平台可作为 FlexUpdater 的参考

### 4.5 字节 Lynx

| 维度 | 数据 |
|---|---|
| **定位** | 高性能跨端框架（TikTok 在用） |
| **架构** | 双线程（UI 线程 + JS 线程）+ 原生渲染 |
| **JS 引擎** | PrimJS（QuickJS 魔改）用于 UI 线程，iOS 用 JSCore |
| **核心创新** | 模板预编译为视图指令，直发 Native 渲染 |
| **月活** | 10 亿+（TikTok、CapCut） |
| **适用性** | ⭐⭐⭐⭐⭐ 第五代动态化架构标杆 |

**核心设计亮点**：
1. **双线程分离**：UI 线程（PrimJS）独占同步渲染，JS 线程跑异步业务逻辑
2. **模板预编译**：开发时将模板编译为视图指令，运行时直接下发 Native，首帧极快
3. **CSS 映射**：现代 CSS → 平台原生样式，视觉一致
4. **框架中立**：模板用 HTML/CSS，渲染用原生控件

**对 FlexKit 的启发**：
- **模板预编译** 是核心优化：JSX → 视图指令 → Native 直渲染，首帧快
- 双线程架构可后期引入：UI 线程保证 60fps，JS 线程不阻塞渲染
- PrimJS 的思路说明 QuickJS 魔改可以做得很快

### 4.6 阿里 DinamicX

| 维度 | 数据 |
|---|---|
| **定位** | 第三代纯模板 DSL 动态化方案 |
| **模板形态** | XML（类 Android Layout XML） |
| **引擎大小** | < 500 KB |
| **渲染方式** | XML → 原生 View 树（无 VM） |
| **表达式** | 内置表达式引擎（`@data{}`, `@triple{}`） |
| **适用性** | ⭐⭐⭐⭐ JSON/XML 模板方案的标杆 |

**对 FlexKit 的启发**：
- 纯声明式模板的审核风险极低、体积极小
- 但表达力不足，复杂交互需要多次下发模板
- 表达式引擎设计可参考（`@data{}`、`@triple{}`）

### 4.7 开源方案对比总结

| 方案 | 类型 | Runtime | 动态化 | VDOM | 性能 | Agent 友好 |
|---|---|---|---|---|---|---|
| **Preact** | JSX→JS | 3KB | ✅ | ✅ | 中 | ⭐⭐⭐⭐⭐ |
| **Inferno** | JSX→JS | 9KB | ✅ | ✅(优化) | 高 | ⭐⭐⭐⭐ |
| **Solid.js** | JSX→DOM | 7KB | ✅ | ❌ | **最高** | ⭐⭐⭐⭐ |
| **Hummer** | JS→Native | <1MB | ✅ | ❌ | 高 | ⭐⭐⭐ |
| **Lynx** | TSX→指令 | 双线程 | ✅ | ❌ | **最高** | ⭐⭐⭐⭐ |
| **DinamicX** | XML→View | <500KB | ✅ | ❌ | 高 | ⭐⭐ |

---

## 五、推荐方案

### 5.1 推荐：方案 A+B 混合（JSX 编写 → JSON IR 下发 → 轻量运行时渲染）

**核心思路**：

```
┌──────────────────────────────────────────────────────────────┐
│                    开发/Agent 阶段                            │
│  Agent 写 JSX（LLM 最擅长的格式）                              │
│  开发者写 JSX（人类最熟悉的格式）                               │
└──────────────────────────┬───────────────────────────────────┘
                           │
                    ┌──────▼──────┐
                    │  FlexKit    │
                    │  Compiler   │
                    │  (SWC 插件) │
                    └──────┬──────┘
                           │
              ┌────────────┼────────────┐
              ▼            ▼            ▼
         JS Bundle     JSON IR     混合模式
         (复杂页面)    (简单页面)   (默认)
              │            │            │
              ▼            ▼            ▼
┌──────────────────────────────────────────────────────────────┐
│                    iOS 运行时                                 │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐ │
│  │ Preact      │  │ JSON        │  │ FlexKit Runtime     │ │
│  │ (3KB)       │  │ Interpreter │  │ (Bridge + Signals)  │ │
│  │             │  │ (10KB)      │  │                     │ │
│  └─────────────┘  └─────────────┘  └─────────────────────┘ │
│                                                               │
│              ┌─────────────────────────┐                     │
│              │ JavaScriptCore          │                     │
│              │ (iOS 系统框架, 0 增量)   │                     │
│              └─────────────────────────┘                     │
└──────────────────────────────────────────────────────────────┘
                           │
                    ┌──────▼──────┐
                    │  Native     │
                    │  SwiftUI    │
                    │  组件渲染    │
                    └─────────────┘
```

### 5.2 为什么是这个方案

| 考量 | 决策 | 理由 |
|---|---|---|
| **Agent 生成** | JSX 语法 | LLM 训练数据中 JSX 最多，生成质量最高 |
| **编译工具** | SWC（Rust） | 比 Babel 快 17x，产物小 5-10%，可嵌入编译服务 |
| **下发格式** | JSON IR（默认）| 包小、加载快、安全可控、可增量 diff |
| **运行时** | Preact 核心 + 自定义 renderer | 3KB 极小，React 兼容，社区成熟 |
| **状态管理** | Signals（借鉴 Solid） | 比 VDOM diff 更精细，更新性能更好 |
| **JS 引擎** | JavaScriptCore | iOS 系统自带，零增量，无审核风险 |

### 5.3 三种运行模式

#### 模式 1：JSON IR 模式（默认，简单页面）

适用于：挂件、卡片、简单列表（Phase 1-2）

```
JSX → 编译器 → JSON IR → 下发 → JSON 解释器 → 原生组件
```

- 包大小：~15 KB（解释器）+ ~5 KB（页面 JSON）= **~20 KB**
- 首帧：~20-40ms
- 无 JS 执行，审核风险极低

#### 模式 2：JS Bundle 模式（复杂页面）

适用于：详情页、结算页、有复杂交互的页面（Phase 3-4）

```
JSX → SWC → JS bundle → 下发 → JSCore 执行 → Preact renderer → 原生组件
```

- 包大小：~3 KB（Preact）+ ~15 KB（bridge）+ ~20 KB（业务）= **~38 KB**
- 首帧：~50-100ms
- 支持完整 JS 能力

#### 模式 3：混合模式（推荐）

编译器根据组件复杂度自动选择：

```typescript
// 编译器分析
function analyzeComponent(ast: AST): 'json' | 'js' {
  const complexity = computeComplexity(ast);
  // 纯声明式 + 简单绑定 → JSON IR
  if (complexity.hasComplexLogic === false && complexity.effectCount <= 2) {
    return 'json';
  }
  // 有复杂逻辑 → JS Bundle
  return 'js';
}
```

### 5.4 编译流水线设计

```
┌────────────┐     ┌────────────┐     ┌────────────┐     ┌────────────┐
│  JSX/TSX   │────▶│  SWC Parse │────▶│  FlexKit   │────▶│  Code Gen  │
│  Source    │     │  → AST     │     │  Analyzer  │     │  JSON / JS │
└────────────┘     └────────────┘     └────────────┘     └────────────┘
                                                                │
                                                    ┌───────────┼───────────┐
                                                    ▼           ▼           ▼
                                              JSON IR     JS Bundle    Type Defs
                                              (.json)     (.js)        (.d.ts)
                                                    │           │           │
                                                    ▼           ▼           ▼
                                                  签名        签名        (开发时)
                                                    │           │
                                                    ▼           ▼
                                                  CDN 下发（版本化 + 灰度）
```

### 5.5 运行时架构

```typescript
// FlexKit Runtime 核心（~18KB gzip）

// 1. Signals 系统（借鉴 Solid.js，细粒度响应式）
function createSignal<T>(initial: T): [() => T, (v: T) => void] {
  let value = initial;
  const subscribers = new Set<() => void>();
  
  const getter = () => {
    if (currentEffect) subscribers.add(currentEffect);
    return value;
  };
  
  const setter = (newValue: T) => {
    if (value === newValue) return;
    value = newValue;
    subscribers.forEach(fn => fn());
  };
  
  return [getter, setter];
}

// 2. 组件注册表
const componentRegistry = new Map<string, ComponentFactory>();

function registerComponent(name: string, factory: ComponentFactory) {
  componentRegistry.set(name, factory);
}

// 3. 渲染器（JSON IR 模式）
function renderJSON(ir: JSONDescriptor, container: NativeContainer) {
  const view = createNativeView(ir.type);
  applyProps(view, ir.props);
  
  for (const child of ir.children) {
    if (typeof child === 'string') {
      view.appendChild(createTextNode(resolveBindings(child)));
    } else {
      renderJSON(child, view);
    }
  }
  
  container.appendChild(view);
}

// 4. 渲染器（JS Bundle 模式 - Preact 自定义 renderer）
function renderJS(element: VNode, container: NativeContainer) {
  // 使用 Preact 的 options hook 拦截 VNode 创建
  // 将 VNode 映射到原生组件而非 DOM
  preact.render(element, container);
}

// 5. Bridge 通信（批量调用，减少桥接开销）
const bridge = {
  callBatch(calls: BridgeCall[]) {
    return nativeBridge.call(JSON.stringify(calls));
  }
};
```

### 5.6 与现有模块的集成

| 已有模块 | 集成方式 |
|---|---|
| **FlexRuntime** | 提供 JSCore 上下文，注入 FlexKit 全局对象 |
| **FlexBridge** | 5 个核心 API 作为 Signals 的数据源 |
| **AgentRuntime** | LLM 生成 JSX → 调用 Compiler API → 得到 JSON/JS |
| **CodeWorkspace** | 存储 JSX 源码 + 编译产物 + 版本管理 |
| **PreviewEngine** | 加载编译产物 → 选择 JSON/JS 渲染器 → 原生渲染 |

### 5.7 实施路径

| 阶段 | 内容 | 时间 | 产出 |
|---|---|---|---|
| **Phase 1** | FlexKit Compiler（SWC 插件）+ JSON IR 规范 | 2 周 | JSX → JSON 编译链 |
| **Phase 2** | JSON 解释器 + 原生渲染器（iOS） | 2 周 | 简单页面可渲染 |
| **Phase 3** | Preact 自定义 renderer（JS Bundle 模式） | 2 周 | 复杂页面可渲染 |
| **Phase 4** | Signals 状态管理 + 热重载 | 1 周 | 响应式更新 |
| **Phase 5** | Agent 集成（LLM → JSX → 编译 → 渲染） | 1 周 | 端到端验证 |
| **总计** | | **8 周** | |

---

## 六、风险与缓解

| 风险 | 影响 | 缓解 |
|---|---|---|
| LLM 生成 JSX 有语法错误 | 编译失败 | 白名单组件 + 编译时校验 + 自动修复（AgentRuntime.debugAndFix） |
| JSCore 无 JIT，JS 执行慢 | 复杂页面卡顿 | 默认 JSON IR 模式（无 JS 执行）；复杂页面用双线程 |
| Preact renderer 映射原生组件有 gap | UI 不一致 | 组件白名单 + 三端统一样式规范 + 自动化截图对比 |
| JSON IR 表达力不足 | 复杂交互无法描述 | 混合模式：简单页面用 JSON，复杂页面用 JS |
| 动态下发被 App Store 拒审 | 无法上线 | JSON IR 纯数据无代码执行，审核风险极低；JS 模式走 JSCore（官方允许） |

---

## 七、总结

**一句话推荐**：用 JSX 写（Agent 友好），编译为 JSON IR 下发（包小速快），复杂场景回退到 JS Bundle（Preact 3KB runtime），运行时用 Signals 做细粒度更新。

**核心优势**：
1. **Agent 友好**：JSX 是 LLM 训练数据最丰富的 UI 语法，生成质量最高
2. **包小速快**：默认 JSON IR 模式 ~20KB，首帧 ~30ms
3. **表达力够**：复杂场景可升级到 JS Bundle 模式，支持完整 JS
4. **渐进式**：Phase 1-2 只做 JSON IR，Phase 3-4 加 JS Bundle
5. **安全可控**：JSON IR 无代码执行，App Store 审核风险极低
6. **生态借力**：SWC（编译）+ Preact（运行时）+ Signals（状态），都是成熟开源项目

---

*文档结束*
