import { analyzeComponent } from '../src/analyzer/component-analyzer';
import { computeComplexity, decideOutputMode } from '../src/analyzer/complexity';
import { parseJSX } from '../src/parser/jsx-parser';
import * as fs from 'fs';
import * as path from 'path';

const fixturesDir = path.join(__dirname, 'fixtures');

function readFixture(name: string): string {
  return fs.readFileSync(path.join(fixturesDir, name), 'utf-8');
}

describe('Component Analyzer', () => {
  test('analyzes simple component', () => {
    const source = readFixture('simple-component.tsx');
    const parsed = parseJSX(source, 'simple-component.tsx');
    const comp = parsed.components[0];

    const result = analyzeComponent(comp.name, comp.body, comp.ast);

    expect(result.name).toBe('SimpleCard');
    expect(result.state.length).toBeGreaterThanOrEqual(1);
    expect(result.state[0].name).toBe('count');
    expect(result.state[0].type).toBe('number');
    expect(result.state[0].initial).toBe(0);
    expect(result.root).not.toBeNull();
    expect(result.root!.type).toBe('View');
  });

  test('extracts props from usage', () => {
    const source = readFixture('simple-component.tsx');
    const parsed = parseJSX(source, 'simple-component.tsx');
    const comp = parsed.components[0];

    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    const propNames = result.props.map(p => p.name);
    expect(propNames).toContain('title');
  });

  test('analyzes conditional render', () => {
    const source = readFixture('conditional-render.tsx');
    const parsed = parseJSX(source, 'conditional-render.tsx');
    const comp = parsed.components[0];

    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.state.length).toBeGreaterThanOrEqual(1);
    expect(result.root).not.toBeNull();
    // Should have children with conditions
    const children = result.root!.children;
    expect(children.length).toBeGreaterThan(0);
  });

  test('analyzes list render', () => {
    const source = readFixture('list-render.tsx');
    const parsed = parseJSX(source, 'list-render.tsx');
    const comp = parsed.components[0];

    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.effects.length).toBeGreaterThanOrEqual(1);
    expect(result.effects[0].trigger).toBeDefined();
  });

  test('analyzes weather card', () => {
    const source = readFixture('weather-card.tsx');
    const parsed = parseJSX(source, 'weather-card.tsx');
    const comp = parsed.components[0];

    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.name).toBe('WeatherCard');
    expect(result.state.length).toBeGreaterThanOrEqual(1);
    expect(result.state[0].name).toBe('temp');
    expect(result.effects.length).toBeGreaterThanOrEqual(1);
    expect(result.root).not.toBeNull();
  });
});

describe('Complexity Analyzer', () => {
  test('simple component has low complexity', () => {
    const source = readFixture('simple-component.tsx');
    const parsed = parseJSX(source, 'simple-component.tsx');
    const comp = parsed.components[0];

    const metrics = computeComplexity(comp.body);
    expect(metrics.stateCount).toBeGreaterThanOrEqual(1);
    expect(metrics.hasComplexLogic).toBe(false);
    expect(decideOutputMode(metrics)).toBe('json');
  });

  test('component with effect has moderate complexity', () => {
    const source = readFixture('weather-card.tsx');
    const parsed = parseJSX(source, 'weather-card.tsx');
    const comp = parsed.components[0];

    const metrics = computeComplexity(comp.body);
    expect(metrics.effectCount).toBeGreaterThanOrEqual(1);
    expect(metrics.stateCount).toBeGreaterThanOrEqual(1);
  });

  test('decideOutputMode returns json for simple components', () => {
    const metrics = {
      hasComplexLogic: false,
      effectCount: 1,
      stateCount: 2,
      nestedDepth: 3,
      conditionalCount: 1,
      loopCount: 0,
    };
    expect(decideOutputMode(metrics)).toBe('json');
  });

  test('decideOutputMode returns js for complex components', () => {
    const metrics = {
      hasComplexLogic: true,
      effectCount: 3,
      stateCount: 5,
      nestedDepth: 6,
      conditionalCount: 4,
      loopCount: 2,
    };
    expect(decideOutputMode(metrics)).toBe('js');
  });

  test('decideOutputMode returns js when too many effects', () => {
    const metrics = {
      hasComplexLogic: false,
      effectCount: 5,
      stateCount: 2,
      nestedDepth: 2,
      conditionalCount: 0,
      loopCount: 0,
    };
    expect(decideOutputMode(metrics)).toBe('js');
  });
});
