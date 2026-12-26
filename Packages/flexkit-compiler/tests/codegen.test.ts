import { generateJSON } from '../src/codegen/json-codegen';
import { generateJS } from '../src/codegen/js-codegen';
import { compile } from '../src/index';
import { validateIR } from '../src/ir/validator';
import { validateComponent, getAllComponents, COMPONENT_WHITELIST } from '../src/components/whitelist';
import * as fs from 'fs';
import * as path from 'path';

const fixturesDir = path.join(__dirname, 'fixtures');

function readFixture(name: string): string {
  return fs.readFileSync(path.join(fixturesDir, name), 'utf-8');
}

describe('JSON Codegen', () => {
  test('generates JSON IR for simple component', () => {
    const source = readFixture('simple-component.tsx');
    const result = generateJSON(source, 'simple-component.tsx');

    expect(result.jsonIR).toBeDefined();
    expect(result.outputMode).toBe('json');
    expect(result.jsonIR!.version).toBe('1.0');
    expect(result.jsonIR!.type).toBe('component');
    expect(result.jsonIR!.name).toBe('SimpleCard');
    expect(result.jsonIR!.root.type).toBe('View');
  });

  test('generates JSON IR for weather card', () => {
    const source = readFixture('weather-card.tsx');
    const result = generateJSON(source, 'weather-card.tsx');

    expect(result.jsonIR).toBeDefined();
    expect(result.jsonIR!.name).toBe('WeatherCard');
    expect(result.jsonIR!.state.length).toBeGreaterThanOrEqual(1);
    expect(result.jsonIR!.effects.length).toBeGreaterThanOrEqual(1);
    expect(result.jsonIR!.styles).toBeDefined();
    expect(result.jsonIR!.styles['card']).toBeDefined();
    expect(result.jsonIR!.bindings).toBeDefined();
  });

  test('generates JSON IR for conditional render', () => {
    const source = readFixture('conditional-render.tsx');
    const result = generateJSON(source, 'conditional-render.tsx');

    expect(result.jsonIR).toBeDefined();
    expect(result.jsonIR!.name).toBe('ConditionalView');
  });

  test('generates JSON IR for list render', () => {
    const source = readFixture('list-render.tsx');
    const result = generateJSON(source, 'list-render.tsx');

    expect(result.jsonIR).toBeDefined();
    expect(result.jsonIR!.name).toBe('ItemList');
  });

  test('JSON IR is valid', () => {
    const source = readFixture('weather-card.tsx');
    const result = generateJSON(source, 'weather-card.tsx');

    expect(result.jsonIR).toBeDefined();
    const warnings = validateIR(result.jsonIR!);
    const errors = warnings.filter(w => w.severity === 'error');
    expect(errors).toHaveLength(0);
  });
});

describe('JS Codegen', () => {
  test('generates JS bundle for complex component', () => {
    const source = readFixture('weather-card.tsx');
    const result = generateJS(source, 'weather-card.tsx');

    expect(result.jsBundle).toBeDefined();
    expect(result.outputMode).toBe('js');
    expect(result.jsBundle!).toContain('WeatherCard');
    expect(result.jsBundle!).toContain('registerComponent');
    expect(result.jsBundle!).toContain('FlexKit');
  });

  test('JS bundle wraps component in IIFE', () => {
    const source = readFixture('simple-component.tsx');
    const result = generateJS(source, 'simple-component.tsx');

    expect(result.jsBundle).toBeDefined();
    expect(result.jsBundle!).toContain('(function(FlexKit)');
    expect(result.jsBundle!).toContain("FlexKit.registerComponent('SimpleCard'");
  });
});

describe('Compile API', () => {
  test('auto mode selects json for simple component', async () => {
    const source = readFixture('simple-component.tsx');
    const result = await compile({ source, mode: 'auto' });

    expect(result.outputMode).toBe('json');
    expect(result.jsonIR).toBeDefined();
  });

  test('explicit json mode', async () => {
    const source = readFixture('simple-component.tsx');
    const result = await compile({ source, mode: 'json' });

    expect(result.outputMode).toBe('json');
    expect(result.jsonIR).toBeDefined();
  });

  test('explicit js mode', async () => {
    const source = readFixture('simple-component.tsx');
    const result = await compile({ source, mode: 'js' });

    expect(result.outputMode).toBe('js');
    expect(result.jsBundle).toBeDefined();
  });

  test('handles empty source', async () => {
    const result = await compile({ source: '' });
    expect(result.warnings.length).toBeGreaterThan(0);
    expect(result.warnings.some(w => w.severity === 'error')).toBe(true);
  });
});

describe('Component Whitelist', () => {
  test('validates known components', () => {
    expect(validateComponent('View')).toBe(true);
    expect(validateComponent('Text')).toBe(true);
    expect(validateComponent('Button')).toBe(true);
    expect(validateComponent('Image')).toBe(true);
    expect(validateComponent('ScrollView')).toBe(true);
    expect(validateComponent('ListView')).toBe(true);
  });

  test('rejects unknown components', () => {
    expect(validateComponent('div')).toBe(false);
    expect(validateComponent('span')).toBe(false);
    expect(validateComponent('CustomWidget')).toBe(false);
  });

  test('getAllComponents returns all whitelisted names', () => {
    const all = getAllComponents();
    expect(all).toContain('View');
    expect(all).toContain('Text');
    expect(all).toContain('Button');
    expect(all.length).toBeGreaterThan(10);
  });

  test('COMPONENT_WHITELIST has all categories', () => {
    expect(COMPONENT_WHITELIST.layout).toBeDefined();
    expect(COMPONENT_WHITELIST.text).toBeDefined();
    expect(COMPONENT_WHITELIST.media).toBeDefined();
    expect(COMPONENT_WHITELIST.interactive).toBeDefined();
    expect(COMPONENT_WHITELIST.feedback).toBeDefined();
    expect(COMPONENT_WHITELIST.navigation).toBeDefined();
  });
});
