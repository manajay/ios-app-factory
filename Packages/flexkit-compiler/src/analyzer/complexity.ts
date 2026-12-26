/**
 * Complexity Analyzer
 *
 * Computes complexity metrics for a component and decides
 * whether it should be output as JSON IR or JS Bundle.
 */

export interface ComplexityMetrics {
  hasComplexLogic: boolean;
  effectCount: number;
  stateCount: number;
  nestedDepth: number;
  conditionalCount: number;
  loopCount: number;
}

/**
 * Compute complexity metrics from a component AST body.
 */
export function computeComplexity(body: any): ComplexityMetrics {
  const metrics: ComplexityMetrics = {
    hasComplexLogic: false,
    effectCount: 0,
    stateCount: 0,
    nestedDepth: 0,
    conditionalCount: 0,
    loopCount: 0,
  };

  if (!body) return metrics;

  const stmts = body.stmts || [];
  for (const stmt of stmts) {
    analyzeNode(stmt, metrics, 0);
  }

  return metrics;
}

function analyzeNode(node: any, metrics: ComplexityMetrics, depth: number): void {
  if (!node || typeof node !== 'object') return;

  // Track nesting depth
  if (depth > metrics.nestedDepth) {
    metrics.nestedDepth = depth;
  }

  switch (node.type) {
    case 'VariableDeclaration':
      for (const decl of node.declarations || []) {
        const init = decl.init;
        if (init && isUseStateCall(init)) {
          metrics.stateCount++;
        }
        if (init) analyzeNode(init, metrics, depth);
      }
      break;

    case 'ExpressionStatement':
      if (node.expression && isUseEffectCall(node.expression)) {
        metrics.effectCount++;
      }
      analyzeNode(node.expression, metrics, depth);
      break;

    case 'CallExpression':
      analyzeNode(node.callee, metrics, depth);
      for (const arg of node.arguments || []) {
        analyzeNode(arg, metrics, depth + 1);
      }
      // Check for .map() calls (list rendering)
      if (node.callee?.type === 'MemberExpression') {
        const method = node.callee.property?.value || node.callee.property?.name;
        if (method === 'map' || method === 'filter' || method === 'reduce' || method === 'forEach') {
          metrics.loopCount++;
        }
      }
      break;

    case 'ArrowFunctionExpression':
    case 'FunctionExpression':
      analyzeNode(node.body, metrics, depth + 1);
      break;

    case 'BlockStatement':
      for (const stmt of node.stmts || []) {
        analyzeNode(stmt, metrics, depth + 1);
      }
      break;

    case 'ReturnStatement':
      analyzeNode(node.argument, metrics, depth);
      break;

    case 'JSXElement':
      for (const child of node.children || []) {
        analyzeNode(child, metrics, depth + 1);
      }
      break;

    case 'JSXExpressionContainer':
      analyzeNode(node.expression, metrics, depth);
      break;

    case 'ConditionalExpression':
      metrics.conditionalCount++;
      analyzeNode(node.test, metrics, depth);
      analyzeNode(node.consequent, metrics, depth);
      analyzeNode(node.alternate, metrics, depth);
      break;

    case 'BinaryExpression':
      if (node.operator === '&&' || node.operator === '||') {
        metrics.conditionalCount++;
      }
      analyzeNode(node.left, metrics, depth);
      analyzeNode(node.right, metrics, depth);
      break;

    case 'ForStatement':
    case 'ForInStatement':
    case 'ForOfStatement':
    case 'WhileStatement':
    case 'DoWhileStatement':
      metrics.loopCount++;
      metrics.hasComplexLogic = true;
      analyzeNode(node.body, metrics, depth + 1);
      break;

    case 'IfStatement':
      metrics.conditionalCount++;
      metrics.hasComplexLogic = true;
      analyzeNode(node.test, metrics, depth);
      analyzeNode(node.consequent, metrics, depth + 1);
      if (node.alternate) analyzeNode(node.alternate, metrics, depth + 1);
      break;

    case 'SwitchStatement':
      metrics.conditionalCount++;
      metrics.hasComplexLogic = true;
      break;

    case 'TryStatement':
      metrics.hasComplexLogic = true;
      analyzeNode(node.block, metrics, depth);
      break;

    default:
      // Recurse into child nodes
      for (const key of Object.keys(node)) {
        const child = node[key];
        if (Array.isArray(child)) {
          child.forEach(c => {
            if (c && typeof c === 'object' && c.type) {
              analyzeNode(c, metrics, depth);
            }
          });
        } else if (child && typeof child === 'object' && child.type) {
          analyzeNode(child, metrics, depth);
        }
      }
  }
}

function isUseStateCall(node: any): boolean {
  if (node.type !== 'CallExpression') return false;
  const callee = node.callee;
  if (callee?.type === 'MemberExpression') {
    const prop = callee.property;
    return prop?.value === 'useState' || prop?.name === 'useState';
  }
  return false;
}

function isUseEffectCall(node: any): boolean {
  if (node.type !== 'CallExpression') return false;
  const callee = node.callee;
  if (callee?.type === 'MemberExpression') {
    const prop = callee.property;
    return prop?.value === 'useEffect' || prop?.name === 'useEffect';
  }
  return false;
}

/**
 * Decide the output mode based on complexity metrics.
 */
export function decideOutputMode(metrics: ComplexityMetrics): 'json' | 'js' {
  // Pure declarative + simple bindings → JSON IR
  if (!metrics.hasComplexLogic && metrics.effectCount <= 2) {
    return 'json';
  }
  // Complex logic → JS Bundle
  return 'js';
}
