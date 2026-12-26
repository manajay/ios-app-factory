/**
 * Native component types and props
 */

export type NativeComponentType = 
  | 'View' 
  | 'Text' 
  | 'Button' 
  | 'Image' 
  | 'TextInput' 
  | 'ScrollView' 
  | 'ListView' 
  | 'Switch' 
  | 'Slider' 
  | 'CheckBox'
  | 'Modal'
  | 'Toast'
  | 'Alert';

export interface NativeStyle {
  // Layout
  width?: number | string;
  height?: number | string;
  padding?: number;
  paddingTop?: number;
  paddingRight?: number;
  paddingBottom?: number;
  paddingLeft?: number;
  margin?: number;
  marginTop?: number;
  marginRight?: number;
  marginBottom?: number;
  marginLeft?: number;
  
  // Flexbox
  flex?: number;
  flexDirection?: 'row' | 'column';
  justifyContent?: 'flex-start' | 'center' | 'flex-end' | 'space-between' | 'space-around';
  alignItems?: 'flex-start' | 'center' | 'flex-end' | 'stretch';
  
  // Appearance
  backgroundColor?: string;
  borderRadius?: number;
  borderWidth?: number;
  borderColor?: string;
  
  // Text
  fontSize?: number;
  fontWeight?: 'normal' | 'bold' | '100' | '200' | '300' | '400' | '500' | '600' | '700' | '800' | '900';
  color?: string;
  textAlign?: 'left' | 'center' | 'right';
}

export interface NativeProps {
  style?: NativeStyle;
  [key: string]: any;
}

export interface NativeComponent {
  type: NativeComponentType;
  props: NativeProps;
  children: (NativeComponent | string)[];
  id: string;
}

/**
 * NativeMapper - Maps component types to native implementations
 */
export class NativeMapper {
  private static componentMap: Map<string, NativeComponentType> = new Map([
    ['view', 'View'],
    ['text', 'Text'],
    ['button', 'Button'],
    ['image', 'Image'],
    ['input', 'TextInput'],
    ['scrollview', 'ScrollView'],
    ['list', 'ListView'],
    ['switch', 'Switch'],
    ['slider', 'Slider'],
    ['checkbox', 'CheckBox'],
    ['modal', 'Modal'],
    ['toast', 'Toast'],
    ['alert', 'Alert'],
  ]);

  /**
   * Map a component type string to native component type
   */
  static map(componentType: string): NativeComponentType | null {
    return this.componentMap.get(componentType.toLowerCase()) || null;
  }

  /**
   * Check if a component type is supported
   */
  static isSupported(componentType: string): boolean {
    return this.componentMap.has(componentType.toLowerCase());
  }

  /**
   * Get all supported component types
   */
  static getSupportedTypes(): string[] {
    return Array.from(this.componentMap.keys());
  }
}
