import { analyzeComponent } from '../src/analyzer/component-analyzer';
import { computeComplexity, decideOutputMode } from '../src/analyzer/complexity';
import { parseJSX } from '../src/parser/jsx-parser';
import { generateJSON } from '../src/codegen/json-codegen';
import { generateJS } from '../src/codegen/js-codegen';
import { buildIR } from '../src/ir/builder';
import { validateIR, assertValidIR } from '../src/ir/validator';
import { getComponentCategory } from '../src/components/whitelist';
import { analyzeExpression, extractDependencies } from '../src/analyzer/expression-analyzer';

describe('Expression Analyzer', () => {
  test('analyzes string literal', () => {
    const result = analyzeExpression({ type: 'StringLiteral', value: 'hello' });
    expect(result.type).toBe('literal');
    expect(result.value).toBe('hello');
  });

  test('analyzes numeric literal', () => {
    const result = analyzeExpression({ type: 'NumericLiteral', value: 42 });
    expect(result.type).toBe('literal');
    expect(result.value).toBe(42);
  });

  test('analyzes boolean literal', () => {
    const result = analyzeExpression({ type: 'BooleanLiteral', value: true });
    expect(result.type).toBe('literal');
    expect(result.value).toBe(true);
  });

  test('analyzes identifier', () => {
    const result = analyzeExpression({ type: 'Identifier', value: 'foo' });
    expect(result.type).toBe('binding');
    expect(result.value).toBe('foo');
    expect(result.dependencies).toContain('foo');
  });

  test('analyzes member expression', () => {
    const result = analyzeExpression({
      type: 'MemberExpression',
      object: { type: 'Identifier', value: 'props' },
      property: { value: 'name' },
    });
    expect(result.type).toBe('binding');
    expect(result.value).toBe('props.name');
  });

  test('analyzes conditional expression', () => {
    const result = analyzeExpression({
      type: 'ConditionalExpression',
      test: { type: 'Identifier', value: 'x' },
      consequent: { type: 'StringLiteral', value: 'a' },
      alternate: { type: 'StringLiteral', value: 'b' },
    });
    expect(result.type).toBe('ternary');
    expect(result.dependencies).toContain('x');
  });

  test('analyzes binary expression', () => {
    const result = analyzeExpression({
      type: 'BinaryExpression',
      operator: '>',
      left: { type: 'Identifier', value: 'x' },
      right: { type: 'NumericLiteral', value: 10 },
    });
    expect(result.type).toBe('comparison');
    expect(result.dependencies).toContain('x');
  });

  test('analyzes unary expression', () => {
    const result = analyzeExpression({
      type: 'UnaryExpression',
      operator: '!',
      argument: { type: 'Identifier', value: 'flag' },
    });
    expect(result.type).toBe('comparison');
  });

  test('analyzes template literal', () => {
    const result = analyzeExpression({
      type: 'TemplateLiteral',
      quasis: [{ value: { cooked: 'hello ' } }, { value: { cooked: '' } }],
      expressions: [{ type: 'Identifier', value: 'name' }],
    });
    expect(result.type).toBe('template');
    expect(result.dependencies).toContain('name');
  });

  test('analyzes logical expression', () => {
    const result = analyzeExpression({
      type: 'LogicalExpression',
      operator: '&&',
      left: { type: 'Identifier', value: 'a' },
      right: { type: 'Identifier', value: 'b' },
    });
    expect(result.type).toBe('logical');
    expect(result.dependencies).toContain('a');
    expect(result.dependencies).toContain('b');
  });

  test('handles null input', () => {
    const result = analyzeExpression(null);
    expect(result.type).toBe('literal');
    expect(result.value).toBeNull();
  });

  test('extractDependencies returns dependencies', () => {
    const deps = extractDependencies({
      type: 'MemberExpression',
      object: { type: 'Identifier', value: 'props' },
      property: { value: 'city' },
    });
    expect(deps).toContain('props.city');
  });
});

describe('Component Category', () => {
  test('returns category for known components', () => {
    expect(getComponentCategory('View')).toBe('layout');
    expect(getComponentCategory('Text')).toBe('text');
    expect(getComponentCategory('Image')).toBe('media');
    expect(getComponentCategory('Button')).toBe('interactive');
    expect(getComponentCategory('Toast')).toBe('feedback');
    expect(getComponentCategory('Navigator')).toBe('navigation');
  });

  test('returns undefined for unknown components', () => {
    expect(getComponentCategory('div')).toBeUndefined();
    expect(getComponentCategory('CustomWidget')).toBeUndefined();
  });
});

describe('IR Validator - error paths', () => {
  test('detects invalid version', () => {
    const ir = {
      version: '2.0' as any,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('version'))).toBe(true);
  });

  test('detects invalid type', () => {
    const ir = {
      version: '1.0' as const,
      type: 'page' as any,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('type'))).toBe(true);
  });

  test('detects missing name', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: '',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('name'))).toBe(true);
  });

  test('detects missing root', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: null as any,
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('Root'))).toBe(true);
  });

  test('detects effect without trigger', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [{ trigger: [], action: { type: 'noop' as const } }],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('trigger'))).toBe(true);
  });

  test('detects effect without action', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [{ trigger: ['x'], action: null as any }],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('action'))).toBe(true);
  });

  test('detects unknown component in tree', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'div', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('whitelist'))).toBe(true);
  });

  test('assertValidIR throws on errors', () => {
    const ir = {
      version: '2.0' as any,
      type: 'component' as const,
      name: '',
      props: [],
      state: [],
      effects: [],
      root: null as any,
      styles: {},
      bindings: {},
    };
    expect(() => assertValidIR(ir)).toThrow('validation failed');
  });

  test('assertValidIR passes for valid IR', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: {},
    };
    expect(() => assertValidIR(ir)).not.toThrow();
  });

  test('warns about binding referencing unknown prop', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: { 'props.missing': { source: 'props' as const, key: 'missing' } },
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('unknown prop'))).toBe(true);
  });

  test('warns about binding referencing unknown state', () => {
    const ir = {
      version: '1.0' as const,
      type: 'component' as const,
      name: 'Test',
      props: [],
      state: [],
      effects: [],
      root: { type: 'View', props: {}, children: [] },
      styles: {},
      bindings: { 'state.missing': { source: 'state' as const, key: 'missing' } },
    };
    const warnings = validateIR(ir);
    expect(warnings.some(w => w.message.includes('unknown state'))).toBe(true);
  });
});

describe('Complexity - advanced patterns', () => {
  test('detects if statements as complex logic', () => {
    const source = `
      function ComplexComp(props) {
        if (props.x > 10) {
          return <View><Text>big</Text></View>;
        }
        return <View><Text>small</Text></View>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.hasComplexLogic).toBe(true);
    expect(metrics.conditionalCount).toBeGreaterThanOrEqual(1);
  });

  test('detects for loops as complex logic', () => {
    const source = `
      function LoopComp(props) {
        let sum = 0;
        for (let i = 0; i < 10; i++) {
          sum += i;
        }
        return <View><Text>{sum}</Text></View>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.hasComplexLogic).toBe(true);
    expect(metrics.loopCount).toBeGreaterThanOrEqual(1);
  });

  test('detects while loops', () => {
    const source = `
      function WhileComp(props) {
        let i = 0;
        while (i < 10) {
          i++;
        }
        return <View><Text>{i}</Text></View>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.hasComplexLogic).toBe(true);
    expect(metrics.loopCount).toBeGreaterThanOrEqual(1);
  });

  test('detects switch statements', () => {
    const source = `
      function SwitchComp(props) {
        switch (props.type) {
          case 'a': return <View><Text>A</Text></View>;
          case 'b': return <View><Text>B</Text></View>;
          default: return <View><Text>Other</Text></View>;
        }
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.hasComplexLogic).toBe(true);
    expect(metrics.conditionalCount).toBeGreaterThanOrEqual(1);
  });

  test('detects try/catch as complex logic', () => {
    const source = `
      function TryComp(props) {
        try {
          const data = JSON.parse(props.input);
          return <View><Text>{data}</Text></View>;
        } catch (e) {
          return <View><Text>Error</Text></View>;
        }
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.hasComplexLogic).toBe(true);
  });

  test('detects .map() as loop', () => {
    const source = `
      function MapComp(props) {
        return (
          <View>
            {props.items.map((item) => <Text>{item.name}</Text>)}
          </View>
        );
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const metrics = computeComplexity(comp.body);
    expect(metrics.loopCount).toBeGreaterThanOrEqual(1);
  });

  test('handles null body', () => {
    const metrics = computeComplexity(null);
    expect(metrics.hasComplexLogic).toBe(false);
    expect(metrics.stateCount).toBe(0);
  });
});

describe('JS Codegen - edge cases', () => {
  test('handles empty source', () => {
    const result = generateJS('', 'empty.tsx');
    expect(result.warnings.some(w => w.severity === 'error')).toBe(true);
  });
});

describe('JSON Codegen - edge cases', () => {
  test('handles empty source', () => {
    const result = generateJSON('', 'empty.tsx');
    expect(result.warnings.some(w => w.severity === 'error')).toBe(true);
  });
});

describe('IR Builder - binding collection', () => {
  test('collects bindings from node props', () => {
    const analysis = {
      name: 'Test',
      props: [{ name: 'title', type: 'string' as const }],
      state: [{ name: 'count', type: 'number' as const, initial: 0 }],
      effects: [],
      root: {
        type: 'View',
        props: { style: '{{styles.card}}' },
        children: [
          {
            type: 'Text',
            props: { value: '{{props.title}}' },
            children: ['{{state.count}}'],
          },
        ],
      },
      warnings: [],
    };

    const ir = buildIR(analysis, { card: { padding: 16 } });
    expect(ir.bindings['props.title']).toBeDefined();
    expect(ir.bindings['state.count']).toBeDefined();
    expect(ir.bindings['styles.card']).toBeDefined();
  });

  test('collects bindings from conditions', () => {
    const analysis = {
      name: 'Test',
      props: [{ name: 'show', type: 'boolean' as const }],
      state: [],
      effects: [],
      root: {
        type: 'View',
        props: {},
        children: [
          {
            type: 'Text',
            props: {},
            children: [],
            condition: {
              type: 'binding' as const,
              value: 'props.show',
              dependencies: ['props.show'],
            },
          },
        ],
      },
      warnings: [],
    };

    const ir = buildIR(analysis, {});
    expect(ir.bindings['props.show']).toBeDefined();
  });

  test('collects bindings from loops', () => {
    const analysis = {
      name: 'Test',
      props: [{ name: 'items', type: 'array' as const }],
      state: [],
      effects: [],
      root: {
        type: 'View',
        props: {},
        children: [
          {
            type: 'Text',
            props: {},
            children: [],
            loop: {
              source: {
                type: 'binding' as const,
                value: 'props.items',
                dependencies: ['props.items'],
              },
              item: 'item',
              index: 'index',
              key: 'item.id',
            },
          },
        ],
      },
      warnings: [],
    };

    const ir = buildIR(analysis, {});
    expect(ir.bindings['props.items']).toBeDefined();
  });
});

describe('Parser - edge cases', () => {
  test('handles variable declaration with arrow function component', () => {
    const source = `
      const MyComp = (props) => {
        return <View><Text>Hello</Text></View>;
      };
    `;
    const parsed = parseJSX(source);
    expect(parsed.components.length).toBeGreaterThanOrEqual(1);
  });

  test('handles import declarations', () => {
    const source = `
      import { something } from 'somewhere';
      function MyComp(props) {
        return <View><Text>Hello</Text></View>;
      }
    `;
    const parsed = parseJSX(source);
    expect(parsed.imports).toContain('somewhere');
  });

  test('handles StyleSheet.create with various value types', () => {
    const source = `
      function MyComp(props) {
        return <View />;
      }
      const styles = FlexKit.StyleSheet.create({
        container: {
          padding: 16,
          margin: -8,
          opacity: 0.5,
          visible: true,
          label: 'hello',
        },
      });
    `;
    const parsed = parseJSX(source);
    expect(parsed.styles['container']).toBeDefined();
    expect(parsed.styles['container'].padding).toBe(16);
    expect(parsed.styles['container'].label).toBe('hello');
    expect(parsed.styles['container'].visible).toBe(true);
  });
});
