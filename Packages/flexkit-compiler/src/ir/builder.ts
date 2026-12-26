/**
 * IR Builder
 *
 * Constructs a FlexKitIR object from analysis results.
 */

import type {
  FlexKitIR,
  BindingMap,
  NodeDescriptor,
} from './types';
import type { AnalysisResult } from '../analyzer/component-analyzer';

/**
 * Build a FlexKitIR from an analysis result.
 */
export function buildIR(
  analysis: AnalysisResult,
  styles: Record<string, Record<string, any>>,
): FlexKitIR {
  const bindings: BindingMap = {};

  // Collect bindings from props
  for (const prop of analysis.props) {
    bindings[`props.${prop.name}`] = { source: 'props', key: prop.name };
  }

  // Collect bindings from state
  for (const state of analysis.state) {
    bindings[`state.${state.name}`] = { source: 'state', key: state.name };
  }

  // Collect bindings from styles
  for (const styleName of Object.keys(styles)) {
    bindings[`styles.${styleName}`] = { source: 'styles', key: styleName };
  }

  // Walk the tree to collect additional bindings
  if (analysis.root) {
    collectBindingsFromNode(analysis.root, bindings);
  }

  return {
    version: '1.0',
    type: 'component',
    name: analysis.name,
    props: analysis.props,
    state: analysis.state,
    effects: analysis.effects,
    root: analysis.root || { type: 'View', props: {}, children: [] },
    styles: styles as Record<string, any>,
    bindings,
  };
}

function collectBindingsFromNode(node: NodeDescriptor, bindings: BindingMap): void {
  // Scan props for binding references
  for (const [key, value] of Object.entries(node.props)) {
    if (typeof value === 'string') {
      const refs = extractBindingRefs(value);
      for (const ref of refs) {
        if (!bindings[ref]) {
          const parts = ref.split('.');
          if (parts.length >= 2) {
            const source = parts[0] as 'props' | 'state' | 'styles';
            const bindingKey = parts.slice(1).join('.');
            if (['props', 'state', 'styles'].includes(source)) {
              bindings[ref] = { source, key: bindingKey };
            }
          }
        }
      }
    }
  }

  // Recurse into children
  for (const child of node.children) {
    if (typeof child !== 'string' && child.type) {
      collectBindingsFromNode(child, bindings);
    }
  }

  // Check condition
  if (node.condition?.dependencies) {
    for (const dep of node.condition.dependencies) {
      if (!bindings[dep]) {
        const parts = dep.split('.');
        if (parts.length >= 2) {
          const source = parts[0] as 'props' | 'state';
          const key = parts.slice(1).join('.');
          if (['props', 'state'].includes(source)) {
            bindings[dep] = { source, key };
          }
        }
      }
    }
  }

  // Check loop
  if (node.loop?.source?.dependencies) {
    for (const dep of node.loop.source.dependencies) {
      if (!bindings[dep]) {
        const parts = dep.split('.');
        if (parts.length >= 2) {
          const source = parts[0] as 'props' | 'state';
          const key = parts.slice(1).join('.');
          if (['props', 'state'].includes(source)) {
            bindings[dep] = { source, key };
          }
        }
      }
    }
  }
}

function extractBindingRefs(value: string): string[] {
  const refs: string[] = [];
  const regex = /\{\{([^}]+)\}\}/g;
  let match;
  while ((match = regex.exec(value)) !== null) {
    refs.push(match[1]);
  }
  return refs;
}
