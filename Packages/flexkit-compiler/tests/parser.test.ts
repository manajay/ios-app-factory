import { parseJSX } from '../src/parser/jsx-parser';
import * as fs from 'fs';
import * as path from 'path';

const fixturesDir = path.join(__dirname, 'fixtures');

function readFixture(name: string): string {
  return fs.readFileSync(path.join(fixturesDir, name), 'utf-8');
}

describe('JSX Parser', () => {
  test('parses a simple component', () => {
    const source = readFixture('simple-component.tsx');
    const result = parseJSX(source, 'simple-component.tsx');

    expect(result.components).toHaveLength(1);
    expect(result.components[0].name).toBe('SimpleCard');
    expect(result.components[0].params).toContain('props');
  });

  test('extracts styles from StyleSheet.create', () => {
    const source = readFixture('simple-component.tsx');
    const result = parseJSX(source, 'simple-component.tsx');

    expect(result.styles).toBeDefined();
    expect(Object.keys(result.styles).length).toBeGreaterThan(0);
    expect(result.styles['card']).toBeDefined();
    expect(result.styles['card'].padding).toBe(16);
    expect(result.styles['title']).toBeDefined();
    expect(result.styles['title'].fontSize).toBe(24);
  });

  test('parses conditional render component', () => {
    const source = readFixture('conditional-render.tsx');
    const result = parseJSX(source, 'conditional-render.tsx');

    expect(result.components).toHaveLength(1);
    expect(result.components[0].name).toBe('ConditionalView');
    expect(result.styles['icon']).toBeDefined();
  });

  test('parses list render component', () => {
    const source = readFixture('list-render.tsx');
    const result = parseJSX(source, 'list-render.tsx');

    expect(result.components).toHaveLength(1);
    expect(result.components[0].name).toBe('ItemList');
    expect(result.styles['row']).toBeDefined();
  });

  test('parses weather card component', () => {
    const source = readFixture('weather-card.tsx');
    const result = parseJSX(source, 'weather-card.tsx');

    expect(result.components).toHaveLength(1);
    expect(result.components[0].name).toBe('WeatherCard');
    expect(result.styles['card']).toBeDefined();
    expect(result.styles['temp']).toBeDefined();
  });

  test('handles inline JSX source', () => {
    const source = `
      function TestComp(props) {
        return <View><Text>Hello</Text></View>;
      }
    `;
    const result = parseJSX(source, 'test.tsx');
    expect(result.components).toHaveLength(1);
    expect(result.components[0].name).toBe('TestComp');
  });

  test('handles empty source', () => {
    const result = parseJSX('', 'empty.tsx');
    expect(result.components).toHaveLength(0);
  });
});
