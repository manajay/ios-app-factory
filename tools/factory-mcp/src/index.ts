#!/usr/bin/env node

import { Server } from '@modelcontextprotocol/sdk/server/index.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import {
  CallToolRequestSchema,
  ListToolsRequestSchema,
  ListResourcesRequestSchema,
  ReadResourceRequestSchema,
} from '@modelcontextprotocol/sdk/types.js';
import { exec } from 'child_process';
import { promisify } from 'util';
import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';
import { permissionManager, PermissionLevel } from './permissions.js';
import { iOSAppClient, createClient } from './iOSAppClient.js';

const execAsync = promisify(exec);
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Project root is 3 levels up from tools/factory-mcp/dist/
const PROJECT_ROOT = path.resolve(__dirname, '../../..');

const server = new Server(
  {
    name: 'factory-mcp',
    version: '1.0.0',
  },
  {
    capabilities: {
      tools: {},
      resources: {},
    },
  }
);

// Tool: list_modules
async function listModules() {
  const packagesDir = path.join(PROJECT_ROOT, 'Packages');
  const packages = await fs.readdir(packagesDir, { withFileTypes: true });
  
  const modules = [];
  for (const pkg of packages) {
    if (!pkg.isDirectory()) continue;
    
    const packageSwift = path.join(packagesDir, pkg.name, 'Package.swift');
    try {
      const content = await fs.readFile(packageSwift, 'utf-8');
      const nameMatch = content.match(/name:\s*"([^"]+)"/);
      const targets = [...content.matchAll(/\.target\s*\(\s*name:\s*"([^"]+)"/g)].map(m => m[1]);
      
      modules.push({
        package: pkg.name,
        name: nameMatch?.[1] || pkg.name,
        targets,
        targetCount: targets.length,
      });
    } catch {
      // Skip if no Package.swift
    }
  }
  
  return {
    content: [
      {
        type: 'text',
        text: JSON.stringify({
          summary: {
            packageCount: modules.length,
            totalTargets: modules.reduce((sum, m) => sum + m.targetCount, 0),
          },
          modules: modules.sort((a, b) => a.name.localeCompare(b.name)),
        }, null, 2),
      },
    ],
  };
}

// Tool: read_module
async function readModule(moduleName: string) {
  const packagesDir = path.join(PROJECT_ROOT, 'Packages');
  const modulePath = path.join(packagesDir, moduleName);
  
  try {
    const packageSwift = path.join(modulePath, 'Package.swift');
    const content = await fs.readFile(packageSwift, 'utf-8');
    
    const nameMatch = content.match(/name:\s*"([^"]+)"/);
    const targets = [...content.matchAll(/\.target\s*\(\s*name:\s*"([^"]+)"/g)].map(m => m[1]);
    const deps = [...content.matchAll(/\.package\s*\(\s*url:\s*"([^"]+)"/g)].map(m => m[1]);
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            name: nameMatch?.[1] || moduleName,
            path: modulePath,
            targets,
            dependencies: deps,
          }, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: `Module not found: ${moduleName}`,
        },
      ],
      isError: true,
    };
  }
}

// Tool: build
async function build(moduleName?: string) {
  const target = moduleName ? `--package Packages/${moduleName}` : '--workspace';
  const cmd = `xcodebuild build ${target} -scheme AppFactory -destination 'generic/platform=iOS'`;
  
  try {
    const { stdout, stderr } = await execAsync(cmd, { cwd: PROJECT_ROOT });
    
    const success = !stderr.includes('error:');
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success,
            module: moduleName || 'all',
            output: success ? 'Build succeeded' : stderr,
          }, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
    };
  }
}

// Tool: test
async function test(moduleName?: string) {
  const target = moduleName ? `--package Packages/${moduleName}` : '--workspace';
  const cmd = `xcodebuild test ${target} -scheme AppFactory -destination 'platform=iOS Simulator,name=iPhone 15'`;
  
  try {
    const { stdout, stderr } = await execAsync(cmd, { cwd: PROJECT_ROOT });
    
    const testMatch = stdout.match(/Test Suite.*passed.*(\d+) tests/);
    const passed = testMatch ? parseInt(testMatch[1]) : 0;
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: !stderr.includes('error:'),
            module: moduleName || 'all',
            testsPassed: passed,
          }, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
    };
  }
}

// Tool: lint_deps
async function lintDeps(packageName?: string) {
  const script = path.join(PROJECT_ROOT, 'scripts/lint-deps.py');
  const args = packageName ? `--package ${packageName} --json` : '--json';
  const cmd = `python3 ${script} ${args}`;
  
  try {
    const { stdout } = await execAsync(cmd, { cwd: PROJECT_ROOT });
    const result = JSON.parse(stdout);
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify(result, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
    };
  }
}

// Tool: dependency_audit
async function dependencyAudit() {
  const script = path.join(PROJECT_ROOT, 'scripts/dependency-audit.py');
  const cmd = `python3 ${script}`;
  
  try {
    const { stdout } = await execAsync(cmd, { cwd: PROJECT_ROOT });
    
    return {
      content: [
        {
          type: 'text',
          text: stdout,
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
    };
  }
}

// Tool: workflow_status
async function workflowStatus() {
  const workflowPath = path.join(PROJECT_ROOT, 'WORKFLOW.md');
  
  try {
    const content = await fs.readFile(workflowPath, 'utf-8');
    
    // Extract phase information
    const phases = [
      { name: 'Phase 1: 需求分析', pattern: /Phase 1.*?需求分析/ },
      { name: 'Phase 2: 方案设计', pattern: /Phase 2.*?方案设计/ },
      { name: 'Phase 3: 研发实现', pattern: /Phase 3.*?研发实现/ },
      { name: 'Phase 4: 测试验证', pattern: /Phase 4.*?测试验证/ },
      { name: 'Phase 5: 评审确认', pattern: /Phase 5.*?评审确认/ },
      { name: 'Phase 6: 发布上线', pattern: /Phase 6.*?发布上线/ },
    ];
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            workflow: '6 Phase Development Workflow',
            phases: phases.map(p => p.name),
            currentPhase: 'Phase 3: 研发实现',
            agentCoordination: 'agent-coordination/ directory',
          }, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
    };
  }
}

// Tool: get_permissions
async function getPermissions() {
  await permissionManager.init();
  const permissions = permissionManager.getPermissions();
  const configPath = permissionManager.getConfigPath();
  
  return {
    content: [
      {
        type: 'text',
        text: JSON.stringify({
          permissions,
          configPath,
          description: 'Permission levels: allow (auto-approve), ask (requires confirmation), never (blocked)',
        }, null, 2),
      },
    ],
  };
}

// Tool: update_permissions
async function updatePermissions(newPermissions: any) {
  await permissionManager.init();
  
  try {
    await permissionManager.updatePermissions(newPermissions);
    const updated = permissionManager.getPermissions();
    
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: true,
            permissions: updated,
            message: 'Permissions updated successfully',
          }, null, 2),
        },
      ],
    };
  } catch (error) {
    return {
      content: [
        {
          type: 'text',
          text: JSON.stringify({
            success: false,
            error: error instanceof Error ? error.message : String(error),
          }, null, 2),
        },
      ],
      isError: true,
    };
  }
}

// List tools
server.setRequestHandler(ListToolsRequestSchema, async () => ({
  tools: [
    {
      name: 'list_modules',
      description: 'List all modules in the project',
      inputSchema: {
        type: 'object',
        properties: {},
      },
    },
    {
      name: 'read_module',
      description: 'Read module details (Package.swift)',
      inputSchema: {
        type: 'object',
        properties: {
          moduleName: {
            type: 'string',
            description: 'Module name (e.g., Core, UI, Media)',
          },
        },
        required: ['moduleName'],
      },
    },
    {
      name: 'build',
      description: 'Build the project or a specific module',
      inputSchema: {
        type: 'object',
        properties: {
          moduleName: {
            type: 'string',
            description: 'Module name (optional, builds all if not specified)',
          },
        },
      },
    },
    {
      name: 'test',
      description: 'Run tests for the project or a specific module',
      inputSchema: {
        type: 'object',
        properties: {
          moduleName: {
            type: 'string',
            description: 'Module name (optional, tests all if not specified)',
          },
        },
      },
    },
    {
      name: 'lint_deps',
      description: 'Check dependency rules (circular deps, undeclared imports, unused deps)',
      inputSchema: {
        type: 'object',
        properties: {
          packageName: {
            type: 'string',
            description: 'Package name (optional, checks all if not specified)',
          },
        },
      },
    },
    {
      name: 'dependency_audit',
      description: 'Generate dependency audit report (hub modules, depth chains, recommendations)',
      inputSchema: {
        type: 'object',
        properties: {},
      },
    },
    {
      name: 'workflow_status',
      description: 'Get current workflow status and phase information',
      inputSchema: {
        type: 'object',
        properties: {},
      },
    },
    {
      name: 'get_permissions',
      description: 'Get current permission configuration',
      inputSchema: {
        type: 'object',
        properties: {},
      },
    },
    {
      name: 'update_permissions',
      description: 'Update permission configuration (allow/ask/never)',
      inputSchema: {
        type: 'object',
        properties: {
          permissions: {
            type: 'object',
            description: 'Permission updates (e.g., {"writeCode": "allow", "deploy": "ask"})',
            properties: {
              readCode: { type: 'string', enum: ['allow', 'ask', 'never'] },
              writeCode: { type: 'string', enum: ['allow', 'ask', 'never'] },
              runTests: { type: 'string', enum: ['allow', 'ask', 'never'] },
              build: { type: 'string', enum: ['allow', 'ask', 'never'] },
              deploy: { type: 'string', enum: ['allow', 'ask', 'never'] },
              network: { type: 'string', enum: ['allow', 'ask', 'never'] },
              fileSystem: { type: 'string', enum: ['allow', 'ask', 'never'] },
            },
          },
        },
        required: ['permissions'],
      },
    },
    // iOS App Runtime Tools
    {
      name: 'ios_app_ping',
      description: 'Check if iOS app is reachable (requires AgentDebugKit running in app)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_status',
      description: 'Get iOS app runtime status (application state, scene info, thermal state, etc.)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_memory',
      description: 'Get iOS app memory usage (physical footprint, virtual memory, page faults, etc.)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_view_hierarchy',
      description: 'Capture iOS app view hierarchy (windows, view controllers, views with properties)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          depth: { type: 'number', description: 'Maximum depth to traverse' },
          includeHidden: { type: 'boolean', description: 'Include hidden views (default: false)' },
        },
      },
    },
    {
      name: 'ios_app_screenshot',
      description: 'Capture iOS app screenshot (returns base64-encoded image)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          format: { type: 'string', enum: ['png', 'jpeg'], description: 'Image format (default: png)' },
          quality: { type: 'number', description: 'JPEG quality 0.0-1.0 (default: 0.8)' },
        },
      },
    },
    {
      name: 'ios_app_info',
      description: 'Get iOS app basic information (bundle ID, version, device info, etc.)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_log_query',
      description: 'Query runtime logs from iOS app with filters for level, category, and limit',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          level: { type: 'string', enum: ['debug', 'info', 'warning', 'error', 'critical'], description: 'Minimum log level' },
          category: { type: 'string', description: 'Filter by log category' },
          limit: { type: 'number', description: 'Maximum entries to return (default: 100)' },
        },
      },
    },
    {
      name: 'ios_app_log_stats',
      description: 'Get log statistics from iOS app (entry counts by level and category)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_log_clear',
      description: 'Clear all runtime log entries on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_network_query',
      description: 'Query network requests from iOS app with filters for host, method, status code, etc.',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          host_filter: { type: 'string', description: 'Filter by request host (partial match)' },
          method: { type: 'string', description: 'Filter by HTTP method (GET, POST, etc.)' },
          statusCode: { type: 'number', description: 'Filter by exact status code' },
          failed: { type: 'boolean', description: 'Filter by success/failure' },
          limit: { type: 'number', description: 'Maximum entries to return (default: 100)' },
        },
      },
    },
    {
      name: 'ios_app_network_stats',
      description: 'Get network statistics from iOS app (request counts, bytes transferred, breakdowns)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_network_detail',
      description: 'Get detailed information about a specific network request (headers, body, timing)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'string', description: 'Request ID (UUID)' },
        },
        required: ['id'],
      },
    },
    {
      name: 'ios_app_network_clear',
      description: 'Clear all recorded network requests on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_network_toggle',
      description: 'Enable or disable network request inspection on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          enabled: { type: 'boolean', description: 'True to enable, false to disable' },
        },
        required: ['enabled'],
      },
    },
    // Performance monitoring tools
    {
      name: 'ios_app_performance_metrics',
      description: 'Get real-time performance metrics (FPS, CPU, memory) from iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          duration: { type: 'number', description: 'Sample duration in milliseconds (default: 1000)' },
        },
      },
    },
    {
      name: 'ios_app_fps_start',
      description: 'Start FPS monitoring on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_fps_stop',
      description: 'Stop FPS monitoring on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_fps_history',
      description: 'Get FPS history from iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          limit: { type: 'number', description: 'Number of samples to return (default: 60)' },
        },
      },
    },
    // Network mock tools
    {
      name: 'ios_app_network_mock_add',
      description: 'Add a mock rule for network requests on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          url: { type: 'string', description: 'URL pattern to match (supports wildcards: *)' },
          method: { type: 'string', description: 'HTTP method (GET, POST, etc.)' },
          statusCode: { type: 'number', description: 'Response status code (default: 200)' },
          responseBody: { type: 'string', description: 'Response body (JSON or text)' },
          responseHeaders: { type: 'object', description: 'Response headers' },
          delay: { type: 'number', description: 'Response delay in seconds (default: 0)' },
          enabled: { type: 'boolean', description: 'Whether the rule is enabled (default: true)' },
        },
        required: ['url'],
      },
    },
    {
      name: 'ios_app_network_mock_list',
      description: 'List all mock rules on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_network_mock_remove',
      description: 'Remove a mock rule by ID on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'string', description: 'Rule ID (UUID)' },
        },
        required: ['id'],
      },
    },
    {
      name: 'ios_app_network_mock_toggle',
      description: 'Enable or disable a mock rule on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'string', description: 'Rule ID (UUID) - omit to toggle all' },
          enabled: { type: 'boolean', description: 'True to enable, false to disable' },
        },
        required: ['enabled'],
      },
    },
    {
      name: 'ios_app_network_mock_clear',
      description: 'Clear all mock rules on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_network_mock_enable',
      description: 'Enable or disable mock interception globally on iOS app',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          enabled: { type: 'boolean', description: 'True to enable, false to disable' },
        },
        required: ['enabled'],
      },
    },
    // 3D visualization tools
    {
      name: 'ios_app_view_3d_data',
      description: 'Export 3D visualization data for view hierarchy (z-position, global coordinates, layer depth)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          includeHidden: { type: 'boolean', description: 'Include hidden views (default: false)' },
          maxDepth: { type: 'number', description: 'Maximum depth to traverse' },
        },
      },
    },
    {
      name: 'ios_app_view_snapshot',
      description: 'Capture snapshot of a specific view by ID',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'number', description: 'View ID from view_3d_data' },
          scale: { type: 'number', description: 'Image scale factor (default: 1.0)' },
        },
        required: ['id'],
      },
    },
    {
      name: 'ios_app_view_find',
      description: 'Find views by type, accessibility identifier, or text content',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          type: { type: 'string', description: 'View class name (e.g., UIButton, UILabel)' },
          accessibilityIdentifier: { type: 'string', description: 'Accessibility identifier' },
          text: { type: 'string', description: 'Text content (for UILabel, UIButton, etc.)' },
        },
      },
    },
    {
      name: 'ios_app_view_highlight',
      description: 'Highlight a view on screen with colored border',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'number', description: 'View ID from view_3d_data' },
          color: { type: 'string', description: 'Highlight color (hex, default: #FF0000)' },
          duration: { type: 'number', description: 'Duration in seconds (default: 3.0, 0 = permanent)' },
        },
        required: ['id'],
      },
    },
    // View modification tools
    {
      name: 'ios_app_view_modify',
      description: 'Modify view properties at runtime (hidden, alpha, frame, backgroundColor, etc.)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'number', description: 'View ID from view_3d_data' },
          hidden: { type: 'boolean', description: 'Set view hidden state' },
          alpha: { type: 'number', description: 'Set view alpha (0.0 - 1.0)' },
          frame: { type: 'string', description: 'Set view frame (format: {{x, y}, {width, height}})' },
          backgroundColor: { type: 'string', description: 'Set background color (hex: #RRGGBB)' },
          cornerRadius: { type: 'number', description: 'Set corner radius' },
          borderWidth: { type: 'number', description: 'Set border width' },
          borderColor: { type: 'string', description: 'Set border color (hex: #RRGGBB)' },
          scale: { type: 'number', description: 'Set scale transform (uniform)' },
          rotation: { type: 'number', description: 'Set rotation angle in degrees' },
        },
        required: ['id'],
      },
    },
    {
      name: 'ios_app_view_reset',
      description: 'Reset view to its original state',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'number', description: 'View ID from view_3d_data' },
        },
        required: ['id'],
      },
    },
    {
      name: 'ios_app_view_animate',
      description: 'Animate view property changes with duration and easing',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          id: { type: 'number', description: 'View ID from view_3d_data' },
          alpha: { type: 'number', description: 'Target alpha' },
          frame: { type: 'string', description: 'Target frame' },
          scale: { type: 'number', description: 'Target scale' },
          rotation: { type: 'number', description: 'Target rotation in degrees' },
          duration: { type: 'number', description: 'Animation duration in seconds (default: 0.3)' },
          delay: { type: 'number', description: 'Animation delay in seconds (default: 0)' },
          curve: { type: 'string', description: 'Animation curve: easeInOut, easeIn, easeOut, linear' },
        },
        required: ['id'],
      },
    },
    // Security tools
    {
      name: 'ios_app_permission_check',
      description: 'Check permission status for system capabilities (camera, location, contacts, etc.)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          capability: { type: 'string', description: 'Specific capability to check (omit to check all)' },
        },
      },
    },
    {
      name: 'ios_app_permission_preflight',
      description: 'Check if required permissions are available before executing a tool',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          toolName: { type: 'string', description: 'Name of the tool to check permissions for' },
        },
        required: ['toolName'],
      },
    },
    {
      name: 'ios_app_sandbox_validate',
      description: 'Validate if a file path is safe and within the app sandbox',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          path: { type: 'string', description: 'File path to validate' },
        },
        required: ['path'],
      },
    },
    {
      name: 'ios_app_sandbox_paths',
      description: 'List all accessible sandbox paths (documents, caches, temporary, bundle)',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    // Log streaming tools
    {
      name: 'ios_app_log_stream_start',
      description: 'Start real-time log streaming via WebSocket',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
          wsPort: { type: 'number', description: 'WebSocket port (default: 50068)' },
        },
      },
    },
    {
      name: 'ios_app_log_stream_stop',
      description: 'Stop real-time log streaming',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
    {
      name: 'ios_app_log_stream_status',
      description: 'Get real-time log streaming status',
      inputSchema: {
        type: 'object',
        properties: {
          host: { type: 'string', description: 'Host address (default: 127.0.0.1)' },
          port: { type: 'number', description: 'Port number (default: 50067)' },
        },
      },
    },
  ],
}));

// Call tool
server.setRequestHandler(CallToolRequestSchema, async (request) => {
  const { name, arguments: args } = request.params;
  
  // 初始化权限管理器
  await permissionManager.init();
  
  // 检查权限
  const hasPermission = await permissionManager.requestToolPermission(name);
  if (!hasPermission) {
    return {
      content: [{ 
        type: 'text', 
        text: `Permission denied for tool '${name}'. Check ${permissionManager.getConfigPath()} to update permissions.` 
      }],
      isError: true,
    };
  }
  
  switch (name) {
    case 'list_modules':
      return await listModules();
    case 'read_module':
      return await readModule(args?.moduleName as string);
    case 'build':
      return await build(args?.moduleName as string | undefined);
    case 'test':
      return await test(args?.moduleName as string | undefined);
    case 'lint_deps':
      return await lintDeps(args?.packageName as string | undefined);
    case 'dependency_audit':
      return await dependencyAudit();
    case 'workflow_status':
      return await workflowStatus();
    case 'get_permissions':
      return await getPermissions();
    case 'update_permissions':
      return await updatePermissions(args?.permissions as any);
    // iOS App Runtime Tools
    case 'ios_app_ping': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const reachable = await client.ping();
      return {
        content: [{ type: 'text', text: JSON.stringify({ reachable, host: args?.host || '127.0.0.1', port: args?.port || 50067 }, null, 2) }],
      };
    }
    case 'ios_app_status': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('app_status');
      return { content: result.content };
    }
    case 'ios_app_memory': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('app_memory');
      return { content: result.content };
    }
    case 'ios_app_view_hierarchy': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_hierarchy', {
        depth: args?.depth,
        includeHidden: args?.includeHidden,
      });
      return { content: result.content };
    }
    case 'ios_app_screenshot': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('screenshot', {
        format: args?.format,
        quality: args?.quality,
      });
      return { content: result.content };
    }
    case 'ios_app_info': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.readResource('app://info');
      return {
        content: [{ type: 'text', text: JSON.stringify(result, null, 2) }],
      };
    }
    case 'ios_app_log_query': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_query', {
        level: args?.level,
        category: args?.category,
        limit: args?.limit,
      });
      return { content: result.content };
    }
    case 'ios_app_log_stats': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_stats');
      return { content: result.content };
    }
    case 'ios_app_log_clear': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_clear');
      return { content: result.content };
    }
    case 'ios_app_network_query': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_query', {
        host: args?.host_filter,
        method: args?.method,
        statusCode: args?.statusCode,
        failed: args?.failed,
        limit: args?.limit,
      });
      return { content: result.content };
    }
    case 'ios_app_network_stats': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_stats');
      return { content: result.content };
    }
    case 'ios_app_network_detail': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_detail', {
        id: args?.id,
      });
      return { content: result.content };
    }
    case 'ios_app_network_clear': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_clear');
      return { content: result.content };
    }
    case 'ios_app_network_toggle': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_toggle', {
        enabled: args?.enabled,
      });
      return { content: result.content };
    }
    // Performance monitoring tools
    case 'ios_app_performance_metrics': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('performance_metrics', {
        duration: args?.duration,
      });
      return { content: result.content };
    }
    case 'ios_app_fps_start': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('fps_start');
      return { content: result.content };
    }
    case 'ios_app_fps_stop': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('fps_stop');
      return { content: result.content };
    }
    case 'ios_app_fps_history': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('fps_history', {
        limit: args?.limit,
      });
      return { content: result.content };
    }
    // Network mock tools
    case 'ios_app_network_mock_add': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_add', {
        url: args?.url,
        method: args?.method,
        statusCode: args?.statusCode,
        responseBody: args?.responseBody,
        responseHeaders: args?.responseHeaders,
        delay: args?.delay,
        enabled: args?.enabled,
      });
      return { content: result.content };
    }
    case 'ios_app_network_mock_list': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_list');
      return { content: result.content };
    }
    case 'ios_app_network_mock_remove': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_remove', {
        id: args?.id,
      });
      return { content: result.content };
    }
    case 'ios_app_network_mock_toggle': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_toggle', {
        id: args?.id,
        enabled: args?.enabled,
      });
      return { content: result.content };
    }
    case 'ios_app_network_mock_clear': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_clear');
      return { content: result.content };
    }
    case 'ios_app_network_mock_enable': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('network_mock_enable', {
        enabled: args?.enabled,
      });
      return { content: result.content };
    }
    // 3D visualization tools
    case 'ios_app_view_3d_data': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_3d_data', {
        includeHidden: args?.includeHidden,
        maxDepth: args?.maxDepth,
      });
      return { content: result.content };
    }
    case 'ios_app_view_snapshot': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_snapshot', {
        id: args?.id,
        scale: args?.scale,
      });
      return { content: result.content };
    }
    case 'ios_app_view_find': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_find', {
        type: args?.type,
        accessibilityIdentifier: args?.accessibilityIdentifier,
        text: args?.text,
      });
      return { content: result.content };
    }
    case 'ios_app_view_highlight': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_highlight', {
        id: args?.id,
        color: args?.color,
        duration: args?.duration,
      });
      return { content: result.content };
    }
    // View modification tools
    case 'ios_app_view_modify': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_modify', {
        id: args?.id,
        hidden: args?.hidden,
        alpha: args?.alpha,
        frame: args?.frame,
        backgroundColor: args?.backgroundColor,
        cornerRadius: args?.cornerRadius,
        borderWidth: args?.borderWidth,
        borderColor: args?.borderColor,
        scale: args?.scale,
        rotation: args?.rotation,
      });
      return { content: result.content };
    }
    case 'ios_app_view_reset': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_reset', {
        id: args?.id,
      });
      return { content: result.content };
    }
    case 'ios_app_view_animate': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('view_animate', {
        id: args?.id,
        alpha: args?.alpha,
        frame: args?.frame,
        scale: args?.scale,
        rotation: args?.rotation,
        duration: args?.duration,
        delay: args?.delay,
        curve: args?.curve,
      });
      return { content: result.content };
    }
    // Security tools
    case 'ios_app_permission_check': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('permission_check', {
        capability: args?.capability,
      });
      return { content: result.content };
    }
    case 'ios_app_permission_preflight': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('permission_preflight', {
        toolName: args?.toolName,
      });
      return { content: result.content };
    }
    case 'ios_app_sandbox_validate': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('sandbox_validate', {
        path: args?.path,
      });
      return { content: result.content };
    }
    case 'ios_app_sandbox_paths': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('sandbox_paths');
      return { content: result.content };
    }
    // Log streaming tools
    case 'ios_app_log_stream_start': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_stream_start', {
        port: args?.wsPort,
      });
      return { content: result.content };
    }
    case 'ios_app_log_stream_stop': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_stream_stop');
      return { content: result.content };
    }
    case 'ios_app_log_stream_status': {
      const client = new iOSAppClient(args?.host as string, args?.port as number);
      const result = await client.callTool('log_stream_status');
      return { content: result.content };
    }
    default:
      return {
        content: [{ type: 'text', text: `Unknown tool: ${name}` }],
        isError: true,
      };
  }
});

// List resources
server.setRequestHandler(ListResourcesRequestSchema, async () => ({
  resources: [
    {
      uri: 'file:///workflow',
      name: 'WORKFLOW.md',
      description: 'Project development workflow (6 phases)',
      mimeType: 'text/markdown',
    },
    {
      uri: 'file:///agent-coordination',
      name: 'agent-coordination/README.md',
      description: 'Agent coordination mechanism',
      mimeType: 'text/markdown',
    },
  ],
}));

// Read resource
server.setRequestHandler(ReadResourceRequestSchema, async (request) => {
  const { uri } = request.params;
  
  let filePath: string;
  if (uri === 'file:///workflow') {
    filePath = path.join(PROJECT_ROOT, 'WORKFLOW.md');
  } else if (uri === 'file:///agent-coordination') {
    filePath = path.join(PROJECT_ROOT, 'agent-coordination/README.md');
  } else {
    throw new Error(`Unknown resource: ${uri}`);
  }
  
  const content = await fs.readFile(filePath, 'utf-8');
  
  return {
    contents: [
      {
        uri,
        mimeType: 'text/markdown',
        text: content,
      },
    ],
  };
});

// Start server
async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
  console.error('factory-mcp server running on stdio');
}

main().catch((error) => {
  console.error('Fatal error:', error);
  process.exit(1);
});
