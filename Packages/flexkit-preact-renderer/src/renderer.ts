/**
 * FlexKit Preact Custom Renderer
 * 
 * Maps Preact VNode to native components via NativeBridge
 */

import { h, render as preactRender, options, VNode, ComponentChildren } from 'preact';
import { NativeBridge } from './bridge';
import { NativeComponent, NativeComponentType, NativeProps } from './native-mapper';

export interface RenderOptions {
  root?: string;
  bridge?: NativeBridge;
}

let componentIdCounter = 0;

function generateId(): string {
  return `fk-${++componentIdCounter}`;
}

/**
 * Convert Preact VNode to NativeComponent tree
 */
function vnodeToNative(vnode: VNode | string | null): NativeComponent | string | null {
  if (vnode === null || vnode === undefined) {
    return null;
  }

  // Text node
  if (typeof vnode === 'string' || typeof vnode === 'number') {
    return String(vnode);
  }

  // Component or element
  const type = vnode.type;
  const props = vnode.props || {};
  
  // Skip function components - call them to get the actual vnode
  if (typeof type === 'function') {
    const result = (type as Function)(props);
    return vnodeToNative(result);
  }

  // HTML element → Native component
  const componentType = type as NativeComponentType;
  const children: (NativeComponent | string)[] = [];

  if (props.children) {
    const childArray = Array.isArray(props.children) ? props.children : [props.children];
    for (const child of childArray) {
      const nativeChild = vnodeToNative(child);
      if (nativeChild !== null) {
        children.push(nativeChild);
      }
    }
  }

  // Extract style and other props
  const nativeProps: NativeProps = {};
  for (const [key, value] of Object.entries(props)) {
    if (key === 'children') continue;
    if (key === 'style' && typeof value === 'object' && value !== null) {
      nativeProps.style = value as any;
    } else if (typeof value !== 'function') {
      nativeProps[key] = value;
    }
  }

  return {
    type: componentType,
    props: nativeProps,
    children,
    id: generateId()
  };
}

/**
 * Send native component tree to native layer
 */
function sendToNative(nativeComponent: NativeComponent | string, bridge: NativeBridge): void {
  if (typeof nativeComponent === 'string') {
    return; // Text nodes are handled by parent
  }

  // Create this component
  bridge.createComponent(nativeComponent.id, nativeComponent.type, nativeComponent.props);

  // Create children
  for (const child of nativeComponent.children) {
    if (typeof child === 'string') {
      // Text child - update parent with text content
      bridge.updateComponent(nativeComponent.id, { text: child });
    } else {
      sendToNative(child, bridge);
    }
  }
}

/**
 * FlexKit Renderer - Custom Preact renderer for native components
 */
export class FlexKitRenderer {
  private bridge: NativeBridge;
  private rootId: string;

  constructor(options: RenderOptions = {}) {
    this.bridge = options.bridge || NativeBridge.getInstance();
    this.rootId = options.root || 'root';
  }

  /**
   * Render a Preact VNode tree to native components
   */
  render(vnode: VNode | any): void {
    // Convert VNode to native component tree
    const nativeTree = vnodeToNative(vnode);
    
    if (nativeTree && typeof nativeTree !== 'string') {
      // Send to native layer
      sendToNative(nativeTree, this.bridge);
    }
  }

  /**
   * Unmount and clean up
   */
  unmount(): void {
    this.bridge.removeComponent(this.rootId);
  }

  /**
   * Get the native bridge instance
   */
  getBridge(): NativeBridge {
    return this.bridge;
  }
}

/**
 * Create a FlexKit renderer instance
 */
export function createRenderer(options: RenderOptions = {}): FlexKitRenderer {
  return new FlexKitRenderer(options);
}

/**
 * Render function - convenience wrapper
 */
export function render(vnode: VNode | any, container: string = 'root'): void {
  const renderer = createRenderer({ root: container });
  renderer.render(vnode);
}
