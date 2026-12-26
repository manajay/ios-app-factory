/**
 * FlexKit JSON IR Type Definitions
 *
 * This module defines the JSON Intermediate Representation (IR) format
 * that serves as the compilation output and the dynamic delivery format.
 */

// ─── Core IR ────────────────────────────────────────────────────────────────

export interface FlexKitIR {
  version: '1.0';
  type: 'component';
  name: string;
  props: PropDefinition[];
  state: StateDefinition[];
  effects: EffectDefinition[];
  root: NodeDescriptor;
  styles: Record<string, Style>;
  bindings: BindingMap;
}

// ─── Props ──────────────────────────────────────────────────────────────────

export interface PropDefinition {
  name: string;
  type: PropType;
  required?: boolean;
  default?: any;
}

export type PropType = 'string' | 'number' | 'boolean' | 'object' | 'array' | 'function';

// ─── State ──────────────────────────────────────────────────────────────────

export interface StateDefinition {
  name: string;
  type: StateType;
  initial: any;
}

export type StateType = 'string' | 'number' | 'boolean' | 'object' | 'array';

// ─── Effects ────────────────────────────────────────────────────────────────

export interface EffectDefinition {
  trigger: string[];
  action: EffectAction;
  onSuccess?: EffectAction;
  onError?: EffectAction;
}

export interface EffectAction {
  type: 'httpGet' | 'httpPost' | 'setState' | 'navigate' | 'callback' | 'noop';
  url?: string;
  key?: string;
  value?: any;
  body?: Record<string, any>;
  params?: Record<string, any>;
}

// ─── Node Descriptor ────────────────────────────────────────────────────────

export interface NodeDescriptor {
  type: string;
  props: Record<string, any>;
  children: (NodeDescriptor | string)[];
  condition?: Expression;
  loop?: LoopDescriptor;
}

// ─── Expressions ────────────────────────────────────────────────────────────

export interface Expression {
  type: ExpressionType;
  value: any;
  dependencies?: string[];
}

export type ExpressionType = 'binding' | 'literal' | 'ternary' | 'comparison' | 'logical' | 'template';

// ─── Loop ───────────────────────────────────────────────────────────────────

export interface LoopDescriptor {
  source: Expression;
  item: string;
  index: string;
  key: string;
}

// ─── Styles ─────────────────────────────────────────────────────────────────

export interface Style {
  [key: string]: string | number | undefined;
}

// ─── Bindings ───────────────────────────────────────────────────────────────

export interface BindingMap {
  [key: string]: Binding;
}

export interface Binding {
  source: 'props' | 'state' | 'styles' | 'computed';
  key: string;
}

// ─── Compile Result ─────────────────────────────────────────────────────────

export interface CompileResult {
  jsonIR?: FlexKitIR;
  jsBundle?: string;
  warnings: CompileWarning[];
  outputMode: 'json' | 'js';
}

export interface CompileWarning {
  message: string;
  line?: number;
  column?: number;
  severity: 'warning' | 'error';
}

// ─── Compile Options ────────────────────────────────────────────────────────

export interface CompileOptions {
  source: string;
  filename?: string;
  mode?: 'json' | 'js' | 'auto';
  optimize?: boolean;
}
