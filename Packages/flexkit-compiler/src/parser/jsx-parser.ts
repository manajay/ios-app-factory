/**
 * JSX Parser
 *
 * Uses SWC to parse JSX/TSX source code into an AST.
 */

import { parseSync } from '@swc/core';

export interface ParsedComponent {
  name: string;
  params: string[];
  body: any; // SWC AST node
  ast: any;  // Full module AST
}

export interface ParseResult {
  components: ParsedComponent[];
  styles: Record<string, Record<string, any>>;
  imports: string[];
  ast: any;
}

/**
 * Parse JSX source code into an AST using SWC.
 */
export function parseJSX(source: string, filename: string = 'component.tsx'): ParseResult {
  const ast = parseSync(source, {
    syntax: 'typescript',
    tsx: true,
  }) as any;

  const components: ParsedComponent[] = [];
  const styles: Record<string, Record<string, any>> = {};
  const imports: string[] = [];

  for (const item of ast.body) {
    if (item.type === 'FunctionDeclaration') {
      components.push(extractFunctionComponent(item, ast));
    } else if (item.type === 'VariableDeclaration') {
      for (const decl of item.declarations) {
        if (decl.init && isComponentFunction(decl.init)) {
          const name = (decl.id as any).value || (decl.id as any).text || 'Anonymous';
          components.push({
            name,
            params: extractParams(decl.init),
            body: decl.init.body,
            ast,
          });
        }
        // Check for StyleSheet.create
        if (decl.init && isStyleSheetCreate(decl.init)) {
          Object.assign(styles, extractStyles(decl.init));
        }
      }
    } else if (item.type === 'ImportDeclaration') {
      imports.push((item.source as any).value);
    }
  }

  return { components, styles, imports, ast };
}

function extractFunctionComponent(node: any, ast: any): ParsedComponent {
  return {
    name: node.identifier?.value || 'Anonymous',
    params: extractParams(node),
    body: node.body,
    ast,
  };
}

function extractParams(node: any): string[] {
  const params = node.parameters || node.params || [];
  if (!params || params.length === 0) return [];
  return params.map((p: any) => {
    if (p.type === 'Identifier') return p.value || p.name || '';
    if (p.type === 'Parameter') {
      const pat = p.pat || p.pattern;
      if (pat?.type === 'Identifier') return pat.value || pat.name || '';
      if (pat?.type === 'ObjectPattern') return 'props';
      if (pat?.type === 'ArrayPattern') return 'args';
    }
    return '';
  }).filter(Boolean);
}

function isComponentFunction(node: any): boolean {
  return node.type === 'FunctionExpression' || node.type === 'ArrowFunctionExpression';
}

function isStyleSheetCreate(node: any): boolean {
  if (node.type !== 'CallExpression') return false;
  const callee = node.callee;
  // FlexKit.StyleSheet.create({...}) or StyleSheet.create({...})
  if (callee?.type === 'MemberExpression') {
    const prop = callee.property;
    const obj = callee.object;
    if (prop?.value === 'create' || prop?.name === 'create') {
      if (obj?.type === 'MemberExpression') {
        const inner = obj.property;
        return inner?.value === 'StyleSheet' || inner?.name === 'StyleSheet';
      }
      if (obj?.type === 'Identifier') {
        return obj.value === 'StyleSheet' || obj.value === 'FlexKit';
      }
    }
  }
  return false;
}

function extractStyles(node: any): Record<string, Record<string, any>> {
  const result: Record<string, Record<string, any>> = {};
  const args = node.arguments;
  if (!args || args.length === 0) return result;

  const arg = args[0];
  const objExpr = arg.expression || arg;
  if (objExpr.type !== 'ObjectExpression') return result;

  for (const prop of objExpr.properties || []) {
    if (prop.type === 'KeyValueProperty' || prop.type === 'Property') {
      const key = getKey(prop.key);
      const value = extractObjectValue(prop.value);
      if (key) {
        result[key] = value;
      }
    }
  }

  return result;
}

function getKey(node: any): string | undefined {
  if (!node) return undefined;
  return node.value || node.name || node.text;
}

function extractObjectValue(node: any): Record<string, any> {
  if (!node) return {};
  const expr = node.expression || node;
  if (expr.type !== 'ObjectExpression') return {};

  const result: Record<string, any> = {};
  for (const prop of expr.properties || []) {
    if (prop.type === 'KeyValueProperty' || prop.type === 'Property') {
      const key = getKey(prop.key);
      const val = extractLiteral(prop.value);
      if (key !== undefined) {
        result[key] = val;
      }
    }
  }
  return result;
}

function extractLiteral(node: any): any {
  if (!node) return null;
  const expr = node.expression || node;

  switch (expr.type) {
    case 'StringLiteral':
      return expr.value;
    case 'NumericLiteral':
      return expr.value;
    case 'BooleanLiteral':
      return expr.value;
    case 'UnaryExpression':
      if (expr.operator === '-' && expr.argument?.type === 'NumericLiteral') {
        return -expr.argument.value;
      }
      return null;
    case 'Identifier':
      if (expr.value === 'undefined') return undefined;
      return `{{${expr.value}}}`;
    default:
      return null;
  }
}
