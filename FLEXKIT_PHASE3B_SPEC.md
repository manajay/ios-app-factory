# FlexKit Phase 3B: JSON Interpreter + Native Renderer + Preact Renderer

## 目标

实现 FlexKit 的运行时渲染层：
1. **JSON IR 解释器**（Swift 实现）：解析 JSON IR 并渲染为原生 SwiftUI 组件
2. **Preact 自定义 renderer**（JS 实现）：将 Preact VNode 映射到原生组件
3. **Bridge 集成**：连接 JS 运行时和 Native 渲染层

## 背景

Phase 3A 已完成编译器，可以将 JSX 编译为 JSON IR 或 JS Bundle。

本阶段实现运行时渲染层，让编译产物可以在 iOS 上运行。

## 交付物

### 1. JSON IR 解释器（`Packages/FlexKit/Sources/FlexRenderer/`）

Swift 实现的 JSON IR 解释器，将 JSON IR 渲染为 SwiftUI 组件。

**核心类**：

```swift
// FlexRenderer.swift
public final class FlexRenderer {
    // 渲染 JSON IR 到 SwiftUI View
    public func render(ir: FlexKitIR) -> AnyView
    
    // 更新已渲染的 View（响应 state 变化）
    public func update(ir: FlexKitIR, state: [String: Any])
}

// IRParser.swift
public struct IRParser {
    // 解析 JSON 字符串为 FlexKitIR
    public static func parse(json: String) throws -> FlexKitIR
}

// ViewBuilder.swift
public struct ViewBuilder {
    // 根据 NodeDescriptor 构建 SwiftUI View
    public static func build(node: NodeDescriptor, context: RenderContext) -> AnyView
}
```

**支持的组件映射**：

| JSON IR type | SwiftUI 组件 |
|---|---|
| View | VStack / HStack / ZStack |
| Text | Text |
| Button | Button |
| Image | Image / AsyncImage |
| TextInput | TextField |
| ScrollView | ScrollView |
| ListView | List / LazyVStack |
| Switch | Toggle |
| Slider | Slider |
| CheckBox | Toggle (with style) |
| Modal | .sheet modifier |
| Toast | .overlay modifier |
| Alert | .alert modifier |

**示例**：

输入 JSON IR：
```json
{
  "type": "View",
  "props": { "style": { "padding": 16 } },
  "children": [
    { "type": "Text", "props": { "style": { "fontSize": 32 } }, "children": ["{{state.temp}}°C"] },
    { "type": "Button", "props": { "title": "查看详情" }, "events": { "onPress": "navigate('detail')" } }
  ]
}
```

输出 SwiftUI：
```swift
VStack {
    Text("\(temp)°C")
        .font(.system(size: 32))
    Button("查看详情") {
        navigate("detail")
    }
}
.padding(16)
```

### 2. Preact 自定义 Renderer（`packages/flexkit-preact-renderer/`）

Node.js/TypeScript 实现的 Preact 自定义 renderer，将 Preact VNode 映射到原生组件。

**核心模块**：

```
packages/flexkit-preact-renderer/
├── package.json
├── src/
│   ├── index.ts              # 入口
│   ├── renderer.ts           # 自定义 renderer
│   ├── native-mapper.ts      # VNode → Native 组件映射
│   ├── bridge.ts             # JS ↔ Native 通信
│   └── preact-config.ts      # Preact 配置（options hook）
└── tests/
    ├── renderer.test.ts
    └── native-mapper.test.ts
```

**工作原理**：

```typescript
// 1. Preact 渲染 JSX
import { h, render } from 'preact';

function WeatherCard(props) {
  return (
    <View style={styles.card}>
      <Text style={styles.temp}>{temp}°C</Text>
      <Button title="查看详情" onPress={() => navigate('detail')} />
    </View>
  );
}

// 2. 自定义 renderer 拦截 VNode 创建
const options = {
  vnode(vnode) {
    // 将 <View> 映射到原生组件
    if (vnode.type === 'View') {
      nativeBridge.createView(vnode.props);
    } else if (vnode.type === 'Text') {
      nativeBridge.createText(vnode.props, vnode.children);
    }
    // ...
  }
};

// 3. Native 端接收指令并渲染
nativeBridge.on('createView', (props) => {
  // 创建 SwiftUI View
});
```

### 3. Bridge 集成（`Packages/FlexKit/Sources/FlexBridge/`）

扩展现有 FlexBridge，添加渲染相关的 API。

**新增 API**：

```swift
// RenderBridge.swift
public final class RenderBridge {
    // 渲染 JSON IR
    public func renderJSON(ir: String) -> AnyView
    
    // 渲染 JS Bundle（通过 Preact renderer）
    public func renderJS(bundle: String) -> AnyView
    
    // 更新 state
    public func updateState(componentId: String, state: [String: Any])
    
    // 调用 effect
    public func callEffect(effectId: String, args: [Any])
}
```

### 4. Signals 状态管理（`packages/flexkit-signals/`）

借鉴 Solid.js 的 Signals 实现，提供细粒度响应式更新。

**核心 API**：

```typescript
// 创建 signal
const [temp, setTemp] = createSignal(0);

// 读取（自动追踪依赖）
console.log(temp()); // 0

// 更新（自动触发依赖的 effect）
setTemp(25);

// 创建 effect
createEffect(() => {
  console.log(`Temperature: ${temp()}°C`);
});
```

**与 Preact 集成**：

```typescript
import { createSignal, createEffect } from '@flexkit/signals';
import { h } from 'preact';

function WeatherCard() {
  const [temp, setTemp] = createSignal(0);
  
  createEffect(() => {
    // 自动在 temp 变化时重新执行
    fetchWeather().then(data => setTemp(data.temperature));
  });
  
  return <Text>{temp()}°C</Text>;
}
```

## 技术约束

1. **SwiftUI**：JSON IR 解释器使用 SwiftUI 渲染
2. **Preact**：JS Bundle 模式使用 Preact 作为运行时
3. **JavaScriptCore**：JS 引擎使用 iOS 系统自带的 JSCore
4. **测试覆盖**：所有模块必须有单元测试，覆盖率 > 80%

## 验收标准

1. **JSON IR 解释器测试通过**：
   - 可以解析 JSON IR
   - 可以渲染为 SwiftUI View
   - 可以更新 state

2. **Preact renderer 测试通过**：
   - 可以拦截 VNode 创建
   - 可以映射到原生组件
   - 可以处理事件

3. **Bridge 集成测试通过**：
   - 可以渲染 JSON IR
   - 可以渲染 JS Bundle
   - 可以更新 state

4. **Signals 测试通过**：
   - 可以创建 signal
   - 可以追踪依赖
   - 可以触发 effect

## 工作量估算

| 任务 | 时间 |
|---|---|
| JSON IR 解释器（Swift） | 5 天 |
| SwiftUI 组件映射 | 3 天 |
| Preact 自定义 renderer | 4 天 |
| Bridge 集成 | 2 天 |
| Signals 状态管理 | 3 天 |
| 测试编写 | 3 天 |
| 文档编写 | 1 天 |
| **总计** | **21 天（3 周）** |

## 参考

- 调研报告：`research/flexkit-dsl-research.md`
- 设计文档：`research/flexkit-design.md`
- Phase 3A 代码：`Packages/flexkit-compiler/`

## 下一步

Phase 3B 完成后：
- Phase 3C：热重载 + Agent 端到端集成 - 2 周
