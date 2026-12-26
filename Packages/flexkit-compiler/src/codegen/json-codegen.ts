/**
 * JSON Codegen
 *
 * Generates JSON IR output from analysis results.
 */

import type { FlexKitIR, CompileResult } from '../ir/types';
import { parseJSX } from '../parser/jsx-parser';
import { analyzeComponent } from '../analyzer/component-analyzer';
import { buildIR } from '../ir/builder';
import { validateIR } from '../ir/validator';

/**
 * Generate JSON IR from JSX source.
 */
export function generateJSON(source: string, filename?: string): CompileResult {
  const warnings: CompileResult['warnings'] = [];

  // Parse
  const parsed = parseJSX(source, filename);

  if (parsed.components.length === 0) {
    warnings.push({
      message: 'No component found in source',
      severity: 'error',
    });
    return { warnings, outputMode: 'json' };
  }

  // Use the first component
  const component = parsed.components[0];

  // Analyze
  const analysis = analyzeComponent(component.name, component.body, component.ast);
  warnings.push(...analysis.warnings);

  // Build IR
  const ir = buildIR(analysis, parsed.styles);

  // Validate
  const validationWarnings = validateIR(ir);
  warnings.push(...validationWarnings);

  return {
    jsonIR: ir,
    warnings,
    outputMode: 'json',
  };
}
