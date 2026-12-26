/**
 * IR Validator
 *
 * Validates a FlexKitIR object for correctness.
 */

import type { FlexKitIR, NodeDescriptor, CompileWarning } from './types';
import { validateComponent } from '../components/whitelist';

/**
 * Validate a FlexKitIR object. Returns an array of warnings/errors.
 */
export function validateIR(ir: FlexKitIR): CompileWarning[] {
  const warnings: CompileWarning[] = [];

  // Version check
  if (ir.version !== '1.0') {
    warnings.push({
      message: `Unsupported IR version: ${ir.version}`,
      severity: 'error',
    });
  }

  // Type check
  if (ir.type !== 'component') {
    warnings.push({
      message: `Invalid IR type: ${ir.type}`,
      severity: 'error',
    });
  }

  // Name check
  if (!ir.name || ir.name.trim() === '') {
    warnings.push({
      message: 'Component name is required',
      severity: 'error',
    });
  }

  // Root node check
  if (!ir.root) {
    warnings.push({
      message: 'Root node is required',
      severity: 'error',
    });
  } else {
    validateNode(ir.root, warnings);
  }

  // Validate effects
  for (let i = 0; i < ir.effects.length; i++) {
    const effect = ir.effects[i];
    if (!effect.trigger || effect.trigger.length === 0) {
      warnings.push({
        message: `Effect ${i} has no trigger dependencies`,
        severity: 'warning',
      });
    }
    if (!effect.action) {
      warnings.push({
        message: `Effect ${i} has no action`,
        severity: 'error',
      });
    }
  }

  // Validate bindings reference existing props/state
  for (const [key, binding] of Object.entries(ir.bindings)) {
    if (binding.source === 'props') {
      const propExists = ir.props.some(p => p.name === binding.key);
      if (!propExists) {
        warnings.push({
          message: `Binding "${key}" references unknown prop "${binding.key}"`,
          severity: 'warning',
        });
      }
    } else if (binding.source === 'state') {
      const stateExists = ir.state.some(s => s.name === binding.key);
      if (!stateExists) {
        warnings.push({
          message: `Binding "${key}" references unknown state "${binding.key}"`,
          severity: 'warning',
        });
      }
    }
  }

  return warnings;
}

function validateNode(node: NodeDescriptor, warnings: CompileWarning[]): void {
  // Check component whitelist
  if (!validateComponent(node.type)) {
    warnings.push({
      message: `Component "${node.type}" is not in the whitelist`,
      severity: 'warning',
    });
  }

  // Validate children
  for (const child of node.children) {
    if (typeof child !== 'string' && child.type) {
      validateNode(child, warnings);
    }
  }
}

/**
 * Validate and throw if there are errors.
 */
export function assertValidIR(ir: FlexKitIR): void {
  const warnings = validateIR(ir);
  const errors = warnings.filter(w => w.severity === 'error');
  if (errors.length > 0) {
    throw new Error(
      `IR validation failed:\n${errors.map(e => `  - ${e.message}`).join('\n')}`
    );
  }
}
