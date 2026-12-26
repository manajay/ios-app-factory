/**
 * Component Analyzer
 *
 * Analyzes a parsed component to extract props, state, effects,
 * and the JSX tree structure.
 */

import { validateComponent } from '../components/whitelist';
import type {
  PropDefinition,
  StateDefinition,
  EffectDefinition,
  NodeDescriptor,
  Expression,
  LoopDescriptor,
  CompileWarning,
} from '../ir/types';

export interface AnalysisResult {
  name: string;
  props: PropDefinition[];
  state: StateDefinition[];
  effects: EffectDefinition[];
  root: NodeDescriptor | null;
  warnings: CompileWarning[];
}

/**
 * Analyze a parsed component AST to extract structural information.
 */
export function analyzeComponent(
  componentName: string,
  body: any,
  fullAst: any,
): AnalysisResult {
  const warnings: CompileWarning[] = [];
  const props: PropDefinition[] = [];
  const state: StateDefinition[] = [];
  const effects: EffectDefinition[] = [];
  let root: NodeDescriptor | null = null;

  if (!body) {
    return { name: componentName, props, state, effects, root, warnings };
  }

  const statements = body.stmts || [];

  for (const stmt of statements) {
    if (stmt.type === 'VariableDeclaration') {
      for (const decl of stmt.declarations) {
        const init = decl.init;
        if (!init) continue;

        // FlexKit.useState(...)
        if (isUseStateCall(init)) {
          const stateDef = extractStateDefinition(decl, init);
          if (stateDef) state.push(stateDef);
        }
      }
    }

    // FlexKit.useEffect(...)
    if (stmt.type === 'ExpressionStatement' && isUseEffectCall(stmt.expression)) {
      const effectDef = extractEffectDefinition(stmt.expression);
      if (effectDef) effects.push(effectDef);
    }

    // return (<JSX>)
    if (stmt.type === 'ReturnStatement' && stmt.argument) {
      root = extractJSXTree(stmt.argument, warnings);
    }
  }

  // Extract props from function parameters
  extractPropsFromParams(body, props);

  return { name: componentName, props, state, effects, root, warnings };
}

// ─── useState ───────────────────────────────────────────────────────────────

function isUseStateCall(node: any): boolean {
  if (node.type !== 'CallExpression') return false;
  const callee = node.callee;
  if (callee?.type === 'MemberExpression') {
    const prop = callee.property;
    const obj = callee.object;
    return (prop?.value === 'useState' || prop?.name === 'useState') &&
      (obj?.value === 'FlexKit' || obj?.type === 'Identifier');
  }
  return false;
}

function extractStateDefinition(decl: any, init: any): StateDefinition | null {
  const id = decl.id;
  if (!id || id.type !== 'ArrayPattern') return null;

  const elements = id.elements || [];
  const nameNode = elements[0];
  const name = nameNode?.value || nameNode?.text || nameNode?.name;
  if (!name) return null;

  const args = init.arguments || [];
  const initialArg = args[0];
  let initial: any = null;
  let type: StateDefinition['type'] = 'string';

  if (initialArg) {
    const expr = initialArg.expression || initialArg;
    switch (expr.type) {
      case 'NumericLiteral':
        initial = expr.value;
        type = 'number';
        break;
      case 'StringLiteral':
        initial = expr.value;
        type = 'string';
        break;
      case 'BooleanLiteral':
        initial = expr.value;
        type = 'boolean';
        break;
      case 'ArrayExpression':
        initial = [];
        type = 'array';
        break;
      case 'ObjectExpression':
        initial = {};
        type = 'object';
        break;
      case 'UnaryExpression':
        if (expr.operator === '-' && expr.argument?.type === 'NumericLiteral') {
          initial = -expr.argument.value;
          type = 'number';
        }
        break;
      default:
        initial = null;
        type = 'string';
    }
  }

  return { name, type, initial };
}

// ─── useEffect ──────────────────────────────────────────────────────────────

function isUseEffectCall(node: any): boolean {
  if (!node || node.type !== 'CallExpression') return false;
  const callee = node.callee;
  if (callee?.type === 'MemberExpression') {
    const prop = callee.property;
    return prop?.value === 'useEffect' || prop?.name === 'useEffect';
  }
  return false;
}

function extractEffectDefinition(node: any): EffectDefinition | null {
  const args = node.arguments || [];
  if (args.length < 1) return null;

  // Extract trigger dependencies (second arg)
  const trigger: string[] = [];
  if (args.length >= 2) {
    const depArg = args[1];
    const depExpr = depArg.expression || depArg;
    if (depExpr.type === 'ArrayExpression') {
      for (const el of depExpr.elements || []) {
        const dep = extractDependencyPath(el.expression || el);
        if (dep) trigger.push(dep);
      }
    }
  }

  // Extract action from callback body
  const callbackArg = args[0];
  const callbackExpr = callbackArg.expression || callbackArg;
  const action = extractEffectAction(callbackExpr);

  return { trigger, action };
}

function extractDependencyPath(node: any): string | null {
  if (!node) return null;
  if (node.type === 'MemberExpression') {
    const obj = extractDependencyPath(node.object);
    const prop = node.property?.value || node.property?.name;
    if (obj && prop) return `${obj}.${prop}`;
  }
  if (node.type === 'Identifier') {
    return node.value || node.name;
  }
  return null;
}

function extractEffectAction(callback: any): EffectDefinition['action'] {
  // Simplified: look for FlexKit.Network.httpGet/httpPost calls
  if (!callback) return { type: 'noop' };

  const body = callback.body;
  if (!body) return { type: 'noop' };

  const stmts = body.stmts || [];
  for (const stmt of stmts) {
    // stmt may be ExpressionStatement or a direct expression
    let call = stmt;
    if (stmt.type === 'ExpressionStatement') {
      call = stmt.expression || stmt;
    }
    if (call.type === 'CallExpression') {
      const callee = call.callee;
      if (callee?.type === 'MemberExpression') {
        const method = callee.property?.value || callee.property?.name;
        if (method === 'httpGet') {
          const url = extractStringArg(call.arguments?.[0]);
          return { type: 'httpGet', url: url || '' };
        }
        if (method === 'httpPost') {
          const url = extractStringArg(call.arguments?.[0]);
          return { type: 'httpPost', url: url || '' };
        }
      }
      // Handle chained calls like .then()
      if (callee?.type === 'MemberExpression') {
        // Recurse into arguments for nested calls
        for (const arg of call.arguments || []) {
          const argExpr = arg.expression || arg;
          if (argExpr.type === 'ArrowFunctionExpression' || argExpr.type === 'FunctionExpression') {
            const innerAction = extractEffectAction(argExpr);
            if (innerAction.type !== 'noop') return innerAction;
          }
        }
      }
    }
  }

  return { type: 'noop' };
}

function extractStringArg(node: any): string | null {
  if (!node) return null;
  const expr = node.expression || node;
  if (expr.type === 'StringLiteral') return expr.value;
  if (expr.type === 'TemplateLiteral') {
    // Simplified: return template as string with placeholders
    const quasis = expr.quasis || [];
    return quasis.map((q: any) => q.value?.cooked || q.value?.raw || '').join('{{}}');
  }
  return null;
}

// ─── Props extraction ───────────────────────────────────────────────────────

function extractPropsFromParams(body: any, props: PropDefinition[]): void {
  // Props are inferred from usage in JSX; for now, we scan JSX for props.xxx
  const allStmts = body?.stmts || [];
  const propsUsed = new Set<string>();

  function scanForPropsAccess(node: any): void {
    if (!node || typeof node !== 'object') return;

    if (node.type === 'MemberExpression') {
      const obj = node.object;
      if (obj?.type === 'Identifier' && (obj.value === 'props' || obj.name === 'props')) {
        const prop = node.property?.value || node.property?.name;
        if (prop) propsUsed.add(prop);
      }
    }

    for (const key of Object.keys(node)) {
      const child = node[key];
      if (Array.isArray(child)) {
        child.forEach(scanForPropsAccess);
      } else if (child && typeof child === 'object' && child.type) {
        scanForPropsAccess(child);
      }
    }
  }

  for (const stmt of allStmts) {
    scanForPropsAccess(stmt);
  }

  for (const propName of propsUsed) {
    props.push({
      name: propName,
      type: 'string', // default; could be inferred from usage
      required: false,
    });
  }
}

// ─── JSX Tree Extraction ────────────────────────────────────────────────────

function extractJSXTree(node: any, warnings: CompileWarning[]): NodeDescriptor | null {
  if (!node) return null;
  const expr = node.expression || node;

  if (expr.type === 'JSXElement') {
    return extractJSXElement(expr, warnings);
  }

  if (expr.type === 'JSXFragment') {
    return extractJSXFragment(expr, warnings);
  }

  // Parenthesized expression
  if (expr.type === 'ParenthesisExpression') {
    return extractJSXTree(expr.expression, warnings);
  }

  return null;
}

function extractJSXElement(node: any, warnings: CompileWarning[]): NodeDescriptor {
  const opening = node.opening;
  const tagName = extractTagName(opening?.name || node.name);

  if (tagName && !validateComponent(tagName)) {
    warnings.push({
      message: `Component "${tagName}" is not in the whitelist`,
      severity: 'warning',
    });
  }

  const props = extractJSXProps(opening?.attributes || node.attributes || []);
  const children = extractJSXChildren(node.children || [], warnings);

  return {
    type: tagName || 'View',
    props,
    children,
  };
}

function extractJSXFragment(node: any, warnings: CompileWarning[]): NodeDescriptor {
  const children = extractJSXChildren(node.children || [], warnings);
  return {
    type: 'View',
    props: {},
    children,
  };
}

function extractTagName(nameNode: any): string | null {
  if (!nameNode) return null;
  if (nameNode.type === 'Identifier') return nameNode.value || nameNode.name;
  if (nameNode.type === 'JSXIdentifier') return nameNode.value || nameNode.name;
  if (nameNode.type === 'JSXMemberExpression') {
    const obj = extractTagName(nameNode.object);
    const prop = nameNode.property?.value || nameNode.property?.name;
    return obj && prop ? `${obj}.${prop}` : prop || null;
  }
  return null;
}

function extractJSXProps(attributes: any[]): Record<string, any> {
  const props: Record<string, any> = {};

  for (const attr of attributes) {
    if (attr.type === 'JSXAttribute') {
      const name = attr.name?.value || attr.name?.name;
      if (!name) continue;

      if (!attr.value) {
        props[name] = true;
      } else {
        props[name] = extractPropValue(attr.value);
      }
    } else if (attr.type === 'JSXSpreadAttribute' || attr.type === 'SpreadElement') {
      // Spread attributes: {...spread}
      const spreadArg = attr.argument || attr.arguments;
      props['__spread'] = extractPropValue(spreadArg);
    }
  }

  return props;
}

function extractPropValue(node: any): any {
  if (!node) return null;

  // Handle JSXExpressionContainer first (before unwrapping)
  if (node.type === 'JSXExpressionContainer') {
    const inner = node.expression;
    // For simple literals, return the value directly
    if (inner?.type === 'StringLiteral') return inner.value;
    if (inner?.type === 'NumericLiteral') return inner.value;
    if (inner?.type === 'BooleanLiteral') return inner.value;
    // For binding references, wrap in {{}}
    return `{{${extractExpressionBinding(inner)}}}`;
  }

  const expr = node.expression || node;

  switch (expr.type) {
    case 'StringLiteral':
      return expr.value;
    case 'NumericLiteral':
      return expr.value;
    case 'BooleanLiteral':
      return expr.value;
    case 'Identifier':
      return `{{${expr.value || expr.name}}}`;
    case 'MemberExpression':
      return `{{${extractExpressionBinding(expr)}}}`;
    default:
      return null;
  }
}

function extractExpressionBinding(node: any): string {
  if (!node) return '';
  if (node.type === 'Identifier') {
    return node.value || node.name;
  }
  if (node.type === 'MemberExpression') {
    const obj = extractExpressionBinding(node.object);
    const prop = node.property?.value || node.property?.name;
    return prop ? `${obj}.${prop}` : obj;
  }
  if (node.type === 'JSXText' || node.type === 'StringLiteral') {
    return node.value || '';
  }
  return 'expression';
}

function extractJSXChildren(children: any[], warnings: CompileWarning[]): (NodeDescriptor | string)[] {
  const result: (NodeDescriptor | string)[] = [];

  for (const child of children) {
    if (child.type === 'JSXText') {
      const text = (child.value || '').trim();
      if (text) result.push(text);
    } else if (child.type === 'JSXElement') {
      const node = extractJSXElement(child, warnings);
      result.push(node);
    } else if (child.type === 'JSXFragment') {
      const node = extractJSXFragment(child, warnings);
      result.push(node);
    } else if (child.type === 'JSXExpressionContainer') {
      const expr = child.expression;
      if (expr?.type === 'JSXElement') {
        // Direct JSX element in expression container
        const node = extractJSXElement(expr, warnings);
        result.push(node);
      } else if (expr?.type === 'BinaryExpression' && (expr.operator === '&&' || expr.operator === '||')) {
        // Conditional: {condition && <Element>}
        const condNode = extractConditionalChild(expr, warnings);
        if (condNode) result.push(condNode);
      } else if (expr?.type === 'ConditionalExpression') {
        // Ternary: {condition ? <A/> : <B/>}
        const condNode = extractConditionalChild(expr, warnings);
        if (condNode) result.push(condNode);
      } else if (expr?.type === 'CallExpression') {
        // List render: {items.map(...)}
        const loopNode = extractLoopChild(expr, warnings);
        if (loopNode) result.push(loopNode);
      } else if (expr?.type !== 'JSXEmptyExpression') {
        // Text expression: {variable}
        const text = extractTextExpression(expr);
        if (text) result.push(text);
      }
    }
  }

  return result;
}

function extractConditionalChild(node: any, warnings: CompileWarning[]): NodeDescriptor | string | null {
  // {condition && <Element>}
  if (node.type === 'BinaryExpression' && node.operator === '&&') {
    const condition = extractExpressionBinding(node.left);
    const right = node.right;
    if (right?.type === 'JSXElement') {
      const element = extractJSXElement(right, warnings);
      element.condition = {
        type: 'binding',
        value: condition,
        dependencies: [condition],
      };
      return element;
    }
  }

  // {condition ? <A/> : <B/>}
  if (node.type === 'ConditionalExpression') {
    const condition = extractExpressionBinding(node.test);
    const consequent = node.consequent;
    if (consequent?.type === 'JSXElement') {
      const element = extractJSXElement(consequent, warnings);
      element.condition = {
        type: 'ternary',
        value: condition,
        dependencies: [condition],
      };
      return element;
    }
  }

  return null;
}

function extractLoopChild(node: any, warnings: CompileWarning[]): NodeDescriptor | null {
  // items.map((item, index) => <Element />)
  if (node.type !== 'CallExpression') return null;
  const callee = node.callee;
  if (callee?.type !== 'MemberExpression') return null;
  const method = callee.property?.value || callee.property?.name;
  if (method !== 'map') return null;

  const source = extractExpressionBinding(callee.object);
  const args = node.arguments || [];
  const callback = args[0];
  if (!callback) return null;

  const cbExpr = callback.expression || callback;
  const params = cbExpr.parameters || [];
  const itemName = params[0]?.value || params[0]?.name || params[0]?.pat?.value || 'item';
  const indexName = params[1]?.value || params[1]?.name || params[1]?.pat?.value || 'index';

  const body = cbExpr.body;
  let childNode: NodeDescriptor | null = null;

  if (body?.type === 'JSXElement') {
    childNode = extractJSXElement(body, warnings);
  } else if (body?.type === 'ParenthesisExpression') {
    childNode = extractJSXTree(body, warnings);
  }

  if (childNode) {
    childNode.loop = {
      source: { type: 'binding', value: source, dependencies: [source] },
      item: itemName,
      index: indexName,
      key: `${itemName}.id`,
    };
  }

  return childNode;
}

function extractTextExpression(node: any): string {
  if (node.type === 'Identifier') {
    return `{{state.${node.value || node.name}}}`;
  }
  if (node.type === 'MemberExpression') {
    const path = extractExpressionBinding(node);
    return `{{${path}}}`;
  }
  if (node.type === 'TemplateLiteral') {
    const quasis = node.quasis || [];
    const expressions = node.expressions || [];
    let result = '';
    for (let i = 0; i < quasis.length; i++) {
      result += quasis[i]?.value?.cooked || quasis[i]?.value?.raw || '';
      if (i < expressions.length) {
        result += `{{${extractExpressionBinding(expressions[i])}}}`;
      }
    }
    return result;
  }
  return '{{expression}}';
}
