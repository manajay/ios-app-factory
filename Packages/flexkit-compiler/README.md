# @flexkit/compiler

FlexKit Compiler — compiles JSX components into JSON IR (Intermediate Representation) or JS Bundles for dynamic delivery to iOS apps.

## Overview

The compiler implements the **Phase 3A** deliverable of the FlexKit dynamic UI framework:

```
JSX Source → SWC Parse → FlexKit Analyzer → JSON IR / JS Bundle
```

- **Simple components** (declarative, ≤2 effects) → JSON IR (lightweight, no JS execution)
- **Complex components** (loops, conditionals, many effects) → JS Bundle (full JS runtime)

## Installation

```bash
cd packages/flexkit-compiler
npm install
```

## Usage

### CLI

```bash
# Compile a single component
npx flexkit-compiler compile WeatherCard.tsx --output ./dist

# Compile multiple components
npx flexkit-compiler compile ./src/components/*.tsx --output ./dist

# Force JSON output
npx flexkit-compiler compile WeatherCard.tsx --output ./dist --mode json

# Force JS output
npx flexkit-compiler compile WeatherCard.tsx --output ./dist --mode js

# Validate a component
npx flexkit-compiler validate WeatherCard.tsx
```

### API

```typescript
import { compile } from '@flexkit/compiler';

const result = await compile({
  source: jsxSource,
  mode: 'auto', // 'json' | 'js' | 'auto'
  optimize: true,
});

if (result.jsonIR) {
  // Simple component → JSON IR
  console.log(result.jsonIR.name);
  console.log(result.jsonIR.root);
}

if (result.jsBundle) {
  // Complex component → JS Bundle
  console.log(result.jsBundle);
}

// Warnings
for (const w of result.warnings) {
  console.log(`[${w.severity}] ${w.message}`);
}
```

## JSON IR Format

The JSON IR is the compilation output and the dynamic delivery format:

```json
{
  "version": "1.0",
  "type": "component",
  "name": "WeatherCard",
  "props": [
    { "name": "city", "type": "string", "required": true }
  ],
  "state": [
    { "name": "temp", "type": "number", "initial": 0 }
  ],
  "effects": [
    {
      "trigger": ["props.city"],
      "action": { "type": "httpGet", "url": "/weather/{{props.city}}" }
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
      }
    ]
  },
  "styles": {
    "card": { "padding": 16, "backgroundColor": "#fff" },
    "temp": { "fontSize": 32, "fontWeight": "bold" }
  },
  "bindings": {
    "state.temp": { "source": "state", "key": "temp" },
    "props.city": { "source": "props", "key": "city" }
  }
}
```

## Component Whitelist

Agents can only use whitelisted components:

| Category | Components |
|---|---|
| Layout | View, ScrollView, ListView, FlatList, StackView |
| Text | Text, TextInput |
| Media | Image, Video |
| Interactive | Button, Switch, Slider, CheckBox |
| Feedback | Toast, Alert, Modal |
| Navigation | Navigator, TabBar |

## Architecture

```
src/
├── index.ts              # Main API entry
├── cli.ts                # CLI entry
├── parser/
│   └── jsx-parser.ts     # SWC-based JSX → AST
├── analyzer/
│   ├── component-analyzer.ts  # Extract props/state/effects/JSX tree
│   ├── expression-analyzer.ts # Analyze expression types & dependencies
│   └── complexity.ts     # Compute complexity → decide JSON vs JS
├── ir/
│   ├── types.ts          # JSON IR type definitions
│   ├── builder.ts        # Build IR from analysis results
│   └── validator.ts      # Validate IR correctness
├── codegen/
│   ├── json-codegen.ts   # Generate JSON IR
│   └── js-codegen.ts     # Generate JS Bundle
└── components/
    └── whitelist.ts      # Component whitelist
```

## Development

```bash
# Build
npm run build

# Test
npm test

# Test with coverage
npm run test:coverage

# Lint
npm run lint
```

## Testing

87 tests covering:
- JSX parsing (SWC integration)
- Component analysis (props, state, effects, JSX tree)
- Expression analysis (bindings, dependencies)
- Complexity metrics (JSON vs JS decision)
- JSON codegen (IR generation, validation)
- JS codegen (bundle generation)
- Component whitelist validation
- CLI commands

## License

MIT
