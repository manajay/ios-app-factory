# FlexKit Phase 3A: Compiler + JSON IR

## 目标

实现 FlexKit Compiler，将 JSX 编译为 JSON IR（中间表示），为动态化下发做准备。

## 背景

调研报告：`research/flexkit-dsl-research.md`

**推荐方案**：JSX 编写 → JSON IR 下发 → 轻量运行时渲染

本阶段实现编译链路：JSX → SWC Parse → FlexKit Analyzer → JSON IR / JS Bundle

## 交付物

### 1. JSON IR 规范（`packages/flexkit-compiler/src/ir/`）

定义 JSON IR 的结构，这是编译产物，也是动态化下发的格式。

```typescript
// JSON IR 类型定义
interface FlexKitIR {
  version: '1.0';
  type: 'component';
  name: string;                    // 组件名
  props: PropDefinition[];         // props 定义
  state: StateDefinition[];        // state 定义
  effects: EffectDefinition[];     // effects 定义
  root: NodeDescriptor;            // 根节点
  styles: Record<string, Style>;   // 样式表
  bindings: BindingMap;            // 数据绑定
}

interface NodeDescriptor {
  type: string;                    // 组件类型（View, Text, Button...）
  props: Record<string, any>;      // 属性
  children: (NodeDescriptor | string)[];  // 子节点
  condition?: Expression;          // 条件渲染
  loop?: LoopDescriptor;           // 列表渲染
}

interface Expression {
  type: 'binding' | 'literal' | 'ternary' | 'comparison';
  value: any;
  dependencies?: string[];         // 依赖的 state/props
}

interface LoopDescriptor {
  source: Expression;              // 数据源
  item: string;                    // 当前项变量名
  index: string;                   // 索引变量名
  key: string;                     // key 表达式
}
```

**示例**：

输入 JSX：
```jsx
function WeatherCard(props) {
  const [temp, setTemp] = FlexKit.useState(0);
  
  FlexKit.useEffect(() => {
    FlexKit.Network.httpGet(`/weather/${props.city}`)
      .then(data => setTemp(data.temperature));
  }, [props.city]);
  
  return (
    <View style={styles.card}>
      <Text style={styles.temp}>{temp}°C</Text>
      {props.showIcon && <Image src={props.iconUrl} style={styles.icon} />}
    </View>
  );
}
```

输出 JSON IR：
```json
{
  "version": "1.0",
  "type": "component",
  "name": "WeatherCard",
  "props": [
    { "name": "city", "type": "string", "required": true },
    { "name": "showIcon", "type": "boolean", "default": false },
    { "name": "iconUrl", "type": "string" }
  ],
  "state": [
    { "name": "temp", "type": "number", "initial": 0 }
  ],
  "effects": [
    {
      "trigger": ["props.city"],
      "action": {
        "type": "httpGet",
        "url": "/weather/{{props.city}}"
      },
      "onSuccess": {
        "type": "setState",
        "key": "temp",
        "value": "{{response.temperature}}"
      }
    }
  ],
  "root": {
    "type": "View",
    "props": { "style": "{{styles.card}}" },
    "children": [
      {
        "type": "Text",
        "props": { "style": "{{styles.temp}}" },
        "children": ["{{state.temp}}°C"]
      },
      {
        "type": "Image",
        "props": {
          "src": "{{props.iconUrl}}",
          "style": "{{styles.icon}}"
        },
        "condition": {
          "type": "binding",
          "value": "props.showIcon"
        },
        "children": []
      }
    ]
  },
  "styles": {
    "card": { "padding": 16, "backgroundColor": "#fff", "borderRadius": 12 },
    "temp": { "fontSize": 32, "fontWeight": "bold" },
    "icon": { "width": 48, "height": 48 }
  },
  "bindings": {
    "state.temp": { "source": "state", "key": "temp" },
    "props.city": { "source": "props", "key": "city" },
    "props.showIcon": { "source": "props", "key": "showIcon" },
    "props.iconUrl": { "source": "props", "key": "iconUrl" }
  }
}
```

### 2. FlexKit Compiler（`packages/flexkit-compiler/`）

Node.js/TypeScript 实现的编译器，使用 SWC 解析 JSX。

**核心模块**：

```
packages/flexkit-compiler/
├── package.json
├── tsconfig.json
├── src/
│   ├── index.ts              # 入口
│   ├── parser/
│   │   └── jsx-parser.ts     # SWC 解析 JSX → AST
│   ├── analyzer/
│   │   ├── component-analyzer.ts  # 分析组件结构
│   │   ├── expression-analyzer.ts # 分析表达式
│   │   └── complexity.ts     # 计算复杂度（决定 JSON/JS）
│   ├── ir/
│   │   ├── types.ts          # JSON IR 类型定义
│   │   ├── builder.ts        # 构建 JSON IR
│   │   └── validator.ts      # 校验 JSON IR
│   ├── codegen/
│   │   ├── json-codegen.ts   # 生成 JSON IR
│   │   └── js-codegen.ts     # 生成 JS Bundle（复杂组件）
│   ├── components/
│   │   └── whitelist.ts      # 组件白名单
│   └── cli.ts                # CLI 入口
└── tests/
    ├── parser.test.ts
    ├── analyzer.test.ts
    ├── codegen.test.ts
    └── fixtures/             # 测试用例
        ├── simple-component.tsx
        ├── conditional-render.tsx
        └── list-render.tsx
```

**CLI 使用**：

```bash
# 编译单个组件
npx flexkit-compiler compile WeatherCard.tsx --output ./dist

# 批量编译
npx flexkit-compiler compile ./src/components/**/*.tsx --output ./dist

# 校验组件
npx flexkit-compiler validate WeatherCard.tsx
```

**API 使用**：

```typescript
import { compile } from '@flexkit/compiler';

const result = await compile({
  source: jsxSource,
  mode: 'auto', // 'json' | 'js' | 'auto'
  optimize: true
});

// result.jsonIR - JSON IR（简单组件）
// result.jsBundle - JS Bundle（复杂组件）
// result.warnings - 编译警告
```

### 3. 组件白名单（`src/components/whitelist.ts`）

Agent 只能使用白名单内的组件，降低生成错误率。

```typescript
const COMPONENT_WHITELIST = {
  // 布局类
  layout: ['View', 'ScrollView', 'ListView', 'FlatList', 'StackView'],
  
  // 文本类
  text: ['Text', 'TextInput'],
  
  // 媒体类
  media: ['Image', 'Video'],
  
  // 交互类
  interactive: ['Button', 'Switch', 'Slider', 'CheckBox'],
  
  // 反馈类
  feedback: ['Toast', 'Alert', 'Modal'],
  
  // 导航类
  navigation: ['Navigator', 'TabBar'],
};

// 校验组件是否在白名单内
function validateComponent(tagName: string): boolean {
  return Object.values(COMPONENT_WHITELIST)
    .flat()
    .includes(tagName);
}
```

### 4. 复杂度分析（`src/analyzer/complexity.ts`）

根据组件复杂度决定输出 JSON IR 还是 JS Bundle。

```typescript
interface ComplexityMetrics {
  hasComplexLogic: boolean;      // 是否有复杂逻辑（循环、递归）
  effectCount: number;           // effect 数量
  stateCount: number;            // state 数量
  nestedDepth: number;           // 嵌套深度
  conditionalCount: number;      // 条件分支数量
  loopCount: number;             // 循环数量
}

function computeComplexity(ast: AST): ComplexityMetrics {
  // 分析 AST，计算复杂度指标
}

function decideOutputMode(metrics: ComplexityMetrics): 'json' | 'js' {
  // 纯声明式 + 简单绑定 → JSON IR
  if (!metrics.hasComplexLogic && metrics.effectCount <= 2) {
    return 'json';
  }
  // 有复杂逻辑 → JS Bundle
  return 'js';
}
```

## 技术约束

1. **SWC**：使用 SWC（Rust 实现的 JS 编译器），比 Babel 快 17x
2. **TypeScript**：编译器用 TypeScript 实现
3. **Node.js**：运行在 Node.js 环境
4. **测试覆盖**：所有模块必须有单元测试，覆盖率 > 80%

## 验收标准

1. **JSON IR 规范完整**：
   - 类型定义完整
   - 示例正确
   - 文档清晰

2. **Compiler 功能完整**：
   - 可以解析 JSX
   - 可以分析组件结构
   - 可以生成 JSON IR
   - 可以生成 JS Bundle（复杂组件）
   - 可以校验组件白名单

3. **CLI 可用**：
   - `flexkit-compiler compile` 命令可用
   - `flexkit-compiler validate` 命令可用

4. **测试通过**：
   - 单元测试覆盖率 > 80%
   - 测试用例覆盖：简单组件、条件渲染、列表渲染

## 工作量估算

| 任务 | 时间 |
|---|---|
| JSON IR 规范设计 | 2 天 |
| JSX Parser（SWC 集成） | 2 天 |
| Component Analyzer | 2 天 |
| JSON Codegen | 2 天 |
| JS Codegen（复杂组件） | 2 天 |
| CLI 实现 | 1 天 |
| 测试编写 | 2 天 |
| 文档编写 | 1 天 |
| **总计** | **14 天（2 周）** |

## 参考

- 调研报告：`research/flexkit-dsl-research.md`
- 设计文档：`research/flexkit-design.md`
- Phase 1-2 代码：`Packages/FlexKit/`

## 下一步

Phase 3A 完成后：
- Phase 3B：JSON 解释器 + 原生渲染器（iOS）+ Preact 自定义 renderer - 3 周
- Phase 3C：Signals 状态管理 + 热重载 + Agent 端到端集成 - 3 周
