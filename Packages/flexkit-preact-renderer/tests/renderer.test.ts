import { h } from 'preact';
import { FlexKitRenderer, createRenderer, render } from '../src/renderer';
import { NativeBridge } from '../src/bridge';
import { NativeMapper } from '../src/native-mapper';

describe('FlexKitRenderer', () => {
  let bridge: NativeBridge;
  let renderer: FlexKitRenderer;

  beforeEach(() => {
    bridge = NativeBridge.getInstance();
    bridge.reset();
    bridge.setNativeAvailable(false); // Keep false so commands stay in queue
    renderer = createRenderer({ bridge });
  });

  afterEach(() => {
    renderer.unmount();
  });

  describe('render', () => {
    it('should render a simple View', () => {
      const vnode = h('View', { style: { padding: 16 } });
      renderer.render(vnode);
      
      const commands = bridge.getPendingCommands();
      expect(commands.length).toBeGreaterThan(0);
      expect(commands[0].type).toBe('create');
      expect(commands[0].payload.type).toBe('View');
    });

    it('should render nested components', () => {
      const vnode = h('View', null,
        h('Text', null, 'Hello'),
        h('Button', { title: 'Click me' })
      );
      renderer.render(vnode);
      
      const commands = bridge.getPendingCommands();
      expect(commands.length).toBeGreaterThanOrEqual(3);
    });

    it('should handle text children', () => {
      const vnode = h('Text', null, 'Hello World');
      renderer.render(vnode);
      
      const commands = bridge.getPendingCommands();
      expect(commands.length).toBeGreaterThan(0);
    });

    it('should handle style props', () => {
      const vnode = h('View', { 
        style: { 
          padding: 16, 
          backgroundColor: '#fff' 
        } 
      });
      renderer.render(vnode);
      
      const commands = bridge.getPendingCommands();
      expect(commands[0].payload.props.style).toBeDefined();
      expect(commands[0].payload.props.style.padding).toBe(16);
    });

    it('should skip function props (event handlers)', () => {
      const vnode = h('Button', { 
        title: 'Click',
        onPress: () => console.log('pressed')
      });
      renderer.render(vnode);
      
      const commands = bridge.getPendingCommands();
      expect(commands[0].payload.props.title).toBe('Click');
      expect(commands[0].payload.props.onPress).toBeUndefined();
    });
  });

  describe('unmount', () => {
    it('should send remove command', () => {
      renderer.unmount();
      
      const commands = bridge.getPendingCommands();
      expect(commands.some(cmd => cmd.type === 'remove')).toBe(true);
    });
  });
});

describe('NativeMapper', () => {
  it('should map view to View', () => {
    expect(NativeMapper.map('view')).toBe('View');
  });

  it('should map text to Text', () => {
    expect(NativeMapper.map('text')).toBe('Text');
  });

  it('should map button to Button', () => {
    expect(NativeMapper.map('button')).toBe('Button');
  });

  it('should be case insensitive', () => {
    expect(NativeMapper.map('VIEW')).toBe('View');
    expect(NativeMapper.map('Text')).toBe('Text');
  });

  it('should return null for unknown types', () => {
    expect(NativeMapper.map('unknown')).toBeNull();
  });

  it('should check if type is supported', () => {
    expect(NativeMapper.isSupported('view')).toBe(true);
    expect(NativeMapper.isSupported('unknown')).toBe(false);
  });

  it('should list all supported types', () => {
    const types = NativeMapper.getSupportedTypes();
    expect(types).toContain('view');
    expect(types).toContain('text');
    expect(types).toContain('button');
  });
});

describe('NativeBridge', () => {
  let bridge: NativeBridge;

  beforeEach(() => {
    bridge = NativeBridge.getInstance();
    bridge.reset();
  });

  it('should be singleton', () => {
    const bridge2 = NativeBridge.getInstance();
    expect(bridge).toBe(bridge2);
  });

  it('should queue commands when native not available', () => {
    bridge.setNativeAvailable(false);
    bridge.createComponent('test-1', 'View', {});
    
    const commands = bridge.getPendingCommands();
    expect(commands.length).toBe(1);
  });

  it('should handle events', () => {
    const handler = jest.fn();
    bridge.on('press', handler);
    
    bridge.handleNativeEvent({
      type: 'press',
      componentId: 'btn-1',
      data: {}
    });
    
    expect(handler).toHaveBeenCalled();
  });

  it('should unsubscribe from events', () => {
    const handler = jest.fn();
    bridge.on('press', handler);
    bridge.off('press', handler);
    
    bridge.handleNativeEvent({
      type: 'press',
      componentId: 'btn-1',
      data: {}
    });
    
    expect(handler).not.toHaveBeenCalled();
  });
});
