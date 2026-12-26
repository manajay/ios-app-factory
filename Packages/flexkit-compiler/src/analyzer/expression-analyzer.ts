/**
 * Expression Analyzer
 *
 * Analyzes JavaScript expressions to determine their type and dependencies.
 */

import type { Expression, ExpressionType } from '../ir/types';

/**
 * Analyze an expression node and return its IR representation.
 */
export function analyzeExpression(node: any): Expression {
  if (!node) {
    return { type: 'literal', value: null };
  }

  const expr = node.expression || node;

  switch (expr.type) {
    case 'StringLiteral':
      return { type: 'literal', value: expr.value };

    case 'NumericLiteral':
      return { type: 'literal', value: expr.value };

    case 'BooleanLiteral':
      return { type: 'literal', value: expr.value };

    case 'Identifier':
      return {
        type: 'binding',
        value: expr.value || expr.name,
        dependencies: [expr.value || expr.name],
      };

    case 'MemberExpression':
      return analyzeMemberExpression(expr);

    case 'ConditionalExpression':
      return analyzeConditionalExpression(expr);

    case 'BinaryExpression':
      return analyzeBinaryExpression(expr);

    case 'UnaryExpression':
      return analyzeUnaryExpression(expr);

    case 'TemplateLiteral':
      return analyzeTemplateLiteral(expr);

    case 'LogicalExpression':
      return analyzeLogicalExpression(expr);

    default:
      return { type: 'literal', value: null };
  }
}

function analyzeMemberExpression(node: any): Expression {
  const path = buildMemberPath(node);
  return {
    type: 'binding',
    value: path,
    dependencies: [path],
  };
}

function analyzeConditionalExpression(node: any): Expression {
  const test = analyzeExpression(node.test);
  const deps = [
    ...(test.dependencies || []),
  ];

  return {
    type: 'ternary',
    value: {
      test: test.value,
      consequent: analyzeExpression(node.consequent).value,
      alternate: analyzeExpression(node.alternate).value,
    },
    dependencies: deps,
  };
}

function analyzeBinaryExpression(node: any): Expression {
  const left = analyzeExpression(node.left);
  const right = analyzeExpression(node.right);
  const deps = [
    ...(left.dependencies || []),
    ...(right.dependencies || []),
  ];

  return {
    type: 'comparison',
    value: {
      operator: node.operator,
      left: left.value,
      right: right.value,
    },
    dependencies: deps,
  };
}

function analyzeUnaryExpression(node: any): Expression {
  const arg = analyzeExpression(node.argument);
  return {
    type: 'comparison',
    value: {
      operator: node.operator,
      operand: arg.value,
    },
    dependencies: arg.dependencies,
  };
}

function analyzeTemplateLiteral(node: any): Expression {
  const quasis = node.quasis || [];
  const expressions = node.expressions || [];
  const deps: string[] = [];

  for (const expr of expressions) {
    const analyzed = analyzeExpression(expr);
    deps.push(...(analyzed.dependencies || []));
  }

  return {
    type: 'template',
    value: { quasis: quasis.length, expressions: expressions.length },
    dependencies: deps,
  };
}

function analyzeLogicalExpression(node: any): Expression {
  const left = analyzeExpression(node.left);
  const right = analyzeExpression(node.right);

  return {
    type: 'logical',
    value: {
      operator: node.operator,
      left: left.value,
      right: right.value,
    },
    dependencies: [
      ...(left.dependencies || []),
      ...(right.dependencies || []),
    ],
  };
}

function buildMemberPath(node: any): string {
  if (node.type === 'Identifier') {
    return node.value || node.name;
  }
  if (node.type === 'MemberExpression') {
    const obj = buildMemberPath(node.object);
    const prop = node.property?.value || node.property?.name;
    return prop ? `${obj}.${prop}` : obj;
  }
  return '';
}

/**
 * Extract all binding references from an expression.
 */
export function extractDependencies(node: any): string[] {
  const expr = analyzeExpression(node);
  return expr.dependencies || [];
}
