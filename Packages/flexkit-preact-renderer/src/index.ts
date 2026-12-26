/**
 * FlexKit Preact Renderer
 * 
 * Custom Preact renderer that maps VNode to native components.
 */

export { FlexKitRenderer, createRenderer } from './renderer';
export { NativeMapper, type NativeComponent, type NativeProps } from './native-mapper';
export { NativeBridge, type BridgeCommand, type BridgeEvent } from './bridge';
export type { RenderOptions } from './renderer';
