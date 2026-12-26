#!/usr/bin/env node

/**
 * FlexKit Compiler CLI
 *
 * Usage:
 *   flexkit-compiler compile <file> --output <dir>
 *   flexkit-compiler validate <file>
 */

import { Command } from 'commander';
import * as fs from 'fs';
import * as path from 'path';
import { compile } from './index';
import { validateIR } from './ir/validator';
import { generateJSON } from './codegen/json-codegen';

const program = new Command();

program
  .name('flexkit-compiler')
  .description('FlexKit Compiler - JSX to JSON IR / JS Bundle')
  .version('1.0.0');

// ─── compile command ────────────────────────────────────────────────────────

program
  .command('compile')
  .description('Compile JSX component(s) to JSON IR or JS Bundle')
  .argument('<files...>', 'JSX/TSX file(s) to compile')
  .option('-o, --output <dir>', 'Output directory', './dist')
  .option('-m, --mode <mode>', 'Output mode: json | js | auto', 'auto')
  .option('--no-optimize', 'Disable optimizations')
  .action(async (files: string[], options: { output: string; mode: string; optimize: boolean }) => {
    const outputDir = path.resolve(options.output);

    // Ensure output directory exists
    if (!fs.existsSync(outputDir)) {
      fs.mkdirSync(outputDir, { recursive: true });
    }

    let hasErrors = false;

    for (const filePattern of files) {
      const resolvedFiles = resolveFiles(filePattern);

      for (const filePath of resolvedFiles) {
        try {
          const source = fs.readFileSync(filePath, 'utf-8');
          const result = await compile({
            source,
            filename: filePath,
            mode: options.mode as any,
            optimize: options.optimize,
          });

          const baseName = path.basename(filePath, path.extname(filePath));

          // Print warnings
          for (const warning of result.warnings) {
            const prefix = warning.severity === 'error' ? 'ERROR' : 'WARN';
            console.error(`  [${prefix}] ${warning.message}`);
            if (warning.severity === 'error') hasErrors = true;
          }

          if (result.jsonIR) {
            const outPath = path.join(outputDir, `${baseName}.json`);
            fs.writeFileSync(outPath, JSON.stringify(result.jsonIR, null, 2));
            console.log(`  ✓ ${filePath} → ${outPath} (JSON IR)`);
          }

          if (result.jsBundle) {
            const outPath = path.join(outputDir, `${baseName}.js`);
            fs.writeFileSync(outPath, result.jsBundle);
            console.log(`  ✓ ${filePath} → ${outPath} (JS Bundle)`);
          }
        } catch (err: any) {
          console.error(`  ✗ ${filePath}: ${err.message}`);
          hasErrors = true;
        }
      }
    }

    if (hasErrors) {
      process.exit(1);
    }
  });

// ─── validate command ───────────────────────────────────────────────────────

program
  .command('validate')
  .description('Validate a JSX component against FlexKit rules')
  .argument('<file>', 'JSX/TSX file to validate')
  .action((file: string) => {
    const filePath = path.resolve(file);

    if (!fs.existsSync(filePath)) {
      console.error(`File not found: ${filePath}`);
      process.exit(1);
    }

    const source = fs.readFileSync(filePath, 'utf-8');
    const result = generateJSON(source, filePath);

    if (result.jsonIR) {
      const warnings = validateIR(result.jsonIR);
      const errors = warnings.filter(w => w.severity === 'error');
      const warns = warnings.filter(w => w.severity === 'warning');

      if (errors.length > 0) {
        console.error(`Validation failed with ${errors.length} error(s):`);
        for (const err of errors) {
          console.error(`  ✗ ${err.message}`);
        }
        process.exit(1);
      }

      if (warns.length > 0) {
        console.warn(`Validation passed with ${warns.length} warning(s):`);
        for (const w of warns) {
          console.warn(`  ⚠ ${w.message}`);
        }
      } else {
        console.log('✓ Validation passed');
      }
    } else {
      console.error('Failed to parse component');
      for (const w of result.warnings) {
        console.error(`  ✗ ${w.message}`);
      }
      process.exit(1);
    }
  });

// ─── Helpers ────────────────────────────────────────────────────────────────

function resolveFiles(pattern: string): string[] {
  // Simple glob handling for *.tsx patterns
  if (pattern.includes('*')) {
    try {
      const { glob } = require('glob');
      return glob.sync(pattern);
    } catch {
      // Fallback: treat as literal file
      return [pattern];
    }
  }
  return [pattern];
}

program.parse();
