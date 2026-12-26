/**
 * FlexKit Compiler
 *
 * Main entry point for the compiler API.
 */

import type { CompileOptions, CompileResult } from './ir/types';
import { parseJSX } from './parser/jsx-parser';
import { analyzeComponent } from './analyzer/component-analyzer';
import { computeComplexity, decideOutputMode } from './analyzer/complexity';
import { generateJSON } from './codegen/json-codegen';
import { generateJS } from './codegen/js-codegen';

export { parseJSX } from './parser/jsx-parser';
export { analyzeComponent } from './analyzer/component-analyzer';
export { computeComplexity, decideOutputMode } from './analyzer/complexity';
export { generateJSON } from './codegen/json-codegen';
export { generateJS } from './codegen/js-codegen';
export { buildIR } from './ir/builder';
export { validateIR, assertValidIR } from './ir/validator';
export { validateComponent, getAllComponents, COMPONENT_WHITELIST } from './components/whitelist';
export * from './ir/types';

/**
 * Compile a JSX component source.
 *
 * @param options - Compile options
 * @returns Compile result with JSON IR or JS Bundle
 */
export async function compile(options: CompileOptions): Promise<CompileResult> {
  const { source, filename, mode = 'auto', optimize = true } = options;

  if (mode === 'json') {
    return generateJSON(source, filename);
  }

  if (mode === 'js') {
    return generateJS(source, filename);
  }

  // Auto mode: analyze complexity and decide
  const parsed = parseJSX(source, filename);

  if (parsed.components.length === 0) {
    return {
      warnings: [{ message: 'No component found in source', severity: 'error' }],
      outputMode: 'json',
    };
  }

  const component = parsed.components[0];
  const body = component.body;
  const metrics = computeComplexity(body);
  const outputMode = decideOutputMode(metrics);

  if (outputMode === 'json') {
    return generateJSON(source, filename);
  } else {
    return generateJS(source, filename);
  }
}
