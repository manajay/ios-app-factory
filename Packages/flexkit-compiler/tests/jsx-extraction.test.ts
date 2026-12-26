import { analyzeComponent } from '../src/analyzer/component-analyzer';
import { parseJSX } from '../src/parser/jsx-parser';
import { generateJSON } from '../src/codegen/json-codegen';

describe('Component Analyzer - JSX tree extraction', () => {
  test('extracts JSX element with props', () => {
    const source = `
      function MyComp(props) {
        return <View style={styles.card}><Text>Hello</Text></View>;
      }
      const styles = FlexKit.StyleSheet.create({
        card: { padding: 16 },
      });
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    expect(result.root!.type).toBe('View');
    expect(result.root!.children.length).toBeGreaterThanOrEqual(1);
  });

  test('extracts JSX fragment', () => {
    const source = `
      function MyComp(props) {
        return <><Text>A</Text><Text>B</Text></>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    expect(result.root!.type).toBe('View');
    expect(result.root!.children.length).toBe(2);
  });

  test('extracts conditional rendering with && operator', () => {
    const source = `
      function MyComp(props) {
        return (
          <View>
            {props.showIcon && <Image src={props.iconUrl} />}
          </View>
        );
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    const children = result.root!.children;
    const conditionalChild = children.find(c => typeof c !== 'string' && (c as any).condition);
    expect(conditionalChild).toBeDefined();
    if (conditionalChild && typeof conditionalChild !== 'string') {
      expect(conditionalChild.condition!.type).toBe('binding');
    }
  });

  test('extracts conditional rendering with ternary', () => {
    const source = `
      function MyComp(props) {
        return (
          <View>
            {props.active ? <Text>Active</Text> : <Text>Inactive</Text>}
          </View>
        );
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
  });

  test('extracts list rendering with .map()', () => {
    const source = `
      function MyComp(props) {
        return (
          <View>
            {props.items.map((item, index) => (
              <View key={item.id}>
                <Text>{item.name}</Text>
              </View>
            ))}
          </View>
        );
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    const children = result.root!.children;
    const loopChild = children.find(c => typeof c !== 'string' && (c as any).loop);
    expect(loopChild).toBeDefined();
    if (loopChild && typeof loopChild !== 'string') {
      expect(loopChild.loop!.item).toBe('item');
      expect(loopChild.loop!.index).toBe('index');
    }
  });

  test('extracts text expressions from JSX children', () => {
    const source = `
      function MyComp(props) {
        const [count, setCount] = FlexKit.useState(0);
        return (
          <View>
            <Text>{count}</Text>
            <Text>{props.title}</Text>
          </View>
        );
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    // Check that text children contain binding references
    const viewChildren = result.root!.children;
    expect(viewChildren.length).toBeGreaterThanOrEqual(2);
  });

  test('warns about non-whitelisted components', () => {
    const source = `
      function MyComp(props) {
        return <div><span>Hello</span></div>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.warnings.some(w => w.message.includes('whitelist'))).toBe(true);
  });

  test('handles component with no return statement', () => {
    const source = `
      function MyComp(props) {
        const [x, setX] = FlexKit.useState(0);
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).toBeNull();
  });

  test('handles state with various initial values', () => {
    const source = `
      function MyComp(props) {
        const [name, setName] = FlexKit.useState('hello');
        const [flag, setFlag] = FlexKit.useState(true);
        const [items, setItems] = FlexKit.useState([]);
        const [config, setConfig] = FlexKit.useState({});
        return <View />;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.state.length).toBe(4);
    expect(result.state[0].type).toBe('string');
    expect(result.state[0].initial).toBe('hello');
    expect(result.state[1].type).toBe('boolean');
    expect(result.state[1].initial).toBe(true);
    expect(result.state[2].type).toBe('array');
    expect(result.state[3].type).toBe('object');
  });

  test('handles negative number initial state', () => {
    const source = `
      function MyComp(props) {
        const [offset, setOffset] = FlexKit.useState(-10);
        return <View />;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.state[0].initial).toBe(-10);
    expect(result.state[0].type).toBe('number');
  });

  test('extracts useEffect with httpPost', () => {
    const source = `
      function MyComp(props) {
        FlexKit.useEffect(() => {
          FlexKit.Network.httpPost('/api/data');
        }, [props.id]);
        return <View />;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.effects.length).toBeGreaterThanOrEqual(1);
    expect(result.effects[0].action.type).toBe('httpPost');
  });

  test('extracts JSX spread attributes', () => {
    const source = `
      function MyComp(props) {
        return <View {...props.style}><Text>Hello</Text></View>;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    expect(result.root!.props['__spread']).toBeDefined();
  });

  test('extracts boolean JSX attributes', () => {
    const source = `
      function MyComp(props) {
        return <Switch disabled />;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    expect(result.root!.props['disabled']).toBe(true);
  });

  test('extracts numeric JSX attributes', () => {
    const source = `
      function MyComp(props) {
        return <View opacity={0.5} />;
      }
    `;
    const parsed = parseJSX(source);
    const comp = parsed.components[0];
    const result = analyzeComponent(comp.name, comp.body, comp.ast);
    expect(result.root).not.toBeNull();
    expect(result.root!.props['opacity']).toBe(0.5);
  });

  test('full pipeline: compile weather card and validate', () => {
    const source = `
      function WeatherCard(props) {
        const [temp, setTemp] = FlexKit.useState(0);
        FlexKit.useEffect(() => {
          FlexKit.Network.httpGet('/weather');
        }, [props.city]);
        return (
          <View style={styles.card}>
            <Text style={styles.temp}>{temp}°C</Text>
            {props.showIcon && <Image src={props.iconUrl} style={styles.icon} />}
          </View>
        );
      }
      const styles = FlexKit.StyleSheet.create({
        card: { padding: 16, backgroundColor: '#fff', borderRadius: 12 },
        temp: { fontSize: 32, fontWeight: 'bold' },
        icon: { width: 48, height: 48 },
      });
    `;
    const result = generateJSON(source, 'WeatherCard.tsx');
    expect(result.jsonIR).toBeDefined();
    const ir = result.jsonIR!;
    expect(ir.name).toBe('WeatherCard');
    expect(ir.state.length).toBeGreaterThanOrEqual(1);
    expect(ir.effects.length).toBeGreaterThanOrEqual(1);
    expect(ir.root.type).toBe('View');
    expect(ir.styles['card']).toBeDefined();
    expect(ir.bindings['state.temp']).toBeDefined();
    expect(ir.bindings['props.city']).toBeDefined();
  });
});
