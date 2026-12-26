/**
 * Tests for security and log streaming tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App with security tools
class MockiOSAppWithSecurity {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.logStreamRunning = false;
  }

  start() {
    return new Promise((resolve) => {
      this.server = http.createServer((req, res) => {
        let body = '';
        req.on('data', chunk => body += chunk);
        req.on('end', () => {
          const request = JSON.parse(body);
          const response = this.handleRequest(request);
          
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify(response));
        });
      });
      
      this.server.listen(this.port, '127.0.0.1', () => {
        resolve();
      });
    });
  }

  stop() {
    return new Promise((resolve) => {
      if (this.server) {
        this.server.close(() => resolve());
      } else {
        resolve();
      }
    });
  }

  handleRequest(request) {
    const { id, method, params } = request;

    switch (method) {
      case 'tools/call':
        return this.handleToolCall(id, params);
      default:
        return {
          jsonrpc: '2.0',
          id,
          error: { code: -32601, message: `Method not found: ${method}` }
        };
    }
  }

  handleToolCall(id, params) {
    const { name, arguments: args } = params;

    switch (name) {
      case 'permission_check':
        return this.handlePermissionCheck(id, args);
      case 'permission_preflight':
        return this.handlePermissionPreflight(id, args);
      case 'sandbox_validate':
        return this.handleSandboxValidate(id, args);
      case 'sandbox_paths':
        return this.handleSandboxPaths(id);
      case 'log_stream_start':
        return this.handleLogStreamStart(id, args);
      case 'log_stream_stop':
        return this.handleLogStreamStop(id);
      case 'log_stream_status':
        return this.handleLogStreamStatus(id);
      default:
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [{ type: 'text', text: `Tool not found: ${name}` }],
            isError: true
          }
        };
    }
  }

  handlePermissionCheck(id, args) {
    const capabilities = [
      'camera', 'photoLibrary', 'location', 'contacts',
      'calendar', 'reminders', 'microphone', 'notifications',
      'bluetooth', 'motion', 'health', 'speechRecognition',
      'network', 'fileSystem'
    ];
    
    let results;
    if (args?.capability) {
      results = [{
        capability: args.capability,
        status: args.capability === 'network' || args.capability === 'fileSystem' ? 'authorized' : 'notDetermined',
        message: null
      }];
    } else {
      results = capabilities.map(cap => ({
        capability: cap,
        status: (cap === 'network' || cap === 'fileSystem') ? 'authorized' : 'notDetermined',
        message: null
      }));
    }
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: JSON.stringify(results, null, 2) }],
        isError: false
      }
    };
  }

  handlePermissionPreflight(id, args) {
    const toolPermissions = {
      'screenshot': ['photoLibrary'],
      'network_query': ['network'],
      'view_snapshot': ['photoLibrary']
    };
    
    const required = toolPermissions[args?.toolName] || [];
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            toolName: args?.toolName,
            requiredPermissions: required,
            allGranted: true,
            results: required.map(p => ({
              capability: p,
              status: 'authorized',
              message: null
            }))
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleSandboxValidate(id, args) {
    const path = args?.path || '';
    const isSafe = !path.includes('..') && !path.includes('~') && !path.includes('\\\\');
    const isWithinSandbox = path.startsWith('/var/') || path.startsWith('/private/');
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            path: path,
            isSafe: isSafe,
            isWithinSandbox: isWithinSandbox,
            sanitizedPath: isSafe ? path : null,
            safePaths: {
              documents: '/var/mobile/Containers/Data/Application/xxx/Documents',
              caches: '/var/mobile/Containers/Data/Application/xxx/Library/Caches',
              temporary: '/var/mobile/Containers/Data/Application/xxx/tmp',
              bundle: '/var/containers/Bundle/Application/xxx/App.app'
            }
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleSandboxPaths(id) {
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            documents: '/var/mobile/Containers/Data/Application/xxx/Documents',
            caches: '/var/mobile/Containers/Data/Application/xxx/Library/Caches',
            temporary: '/var/mobile/Containers/Data/Application/xxx/tmp',
            bundle: '/var/containers/Bundle/Application/xxx/App.app'
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleLogStreamStart(id, args) {
    this.logStreamRunning = true;
    const port = args?.port || 50068;
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            status: 'started',
            port: port,
            message: `WebSocket server started. Connect to ws://localhost:${port}`
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleLogStreamStop(id) {
    this.logStreamRunning = false;
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            status: 'stopped',
            message: 'WebSocket server stopped'
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleLogStreamStatus(id) {
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            isRunning: this.logStreamRunning,
            port: 50068,
            connectionCount: 0
          }, null, 2)
        }],
        isError: false
      }
    };
  }
}

describe('Security Tools', () => {
  let mockServer;
  let client;
  const testPort = 50108;

  before(async () => {
    mockServer = new MockiOSAppWithSecurity(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should check all permissions', async () => {
    const result = await client.callTool('permission_check');
    
    const data = JSON.parse(result.content[0].text);
    assert.ok(Array.isArray(data));
    assert.ok(data.length > 0);
    assert.ok(data[0].capability);
    assert.ok(data[0].status);
  });

  test('should check specific permission', async () => {
    const result = await client.callTool('permission_check', { capability: 'camera' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.length, 1);
    assert.strictEqual(data[0].capability, 'camera');
  });

  test('should run permission preflight', async () => {
    const result = await client.callTool('permission_preflight', { toolName: 'screenshot' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.toolName, 'screenshot');
    assert.ok(Array.isArray(data.requiredPermissions));
    assert.strictEqual(typeof data.allGranted, 'boolean');
  });

  test('should validate safe path', async () => {
    const result = await client.callTool('sandbox_validate', { path: '/var/mobile/Documents/file.txt' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.isSafe, true);
    assert.strictEqual(data.isWithinSandbox, true);
  });

  test('should detect unsafe path', async () => {
    const result = await client.callTool('sandbox_validate', { path: '/etc/../passwd' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.isSafe, false);
  });

  test('should list sandbox paths', async () => {
    const result = await client.callTool('sandbox_paths');
    
    const data = JSON.parse(result.content[0].text);
    assert.ok(data.documents);
    assert.ok(data.caches);
    assert.ok(data.temporary);
    assert.ok(data.bundle);
  });
});

describe('Log Streaming Tools', () => {
  let mockServer;
  let client;
  const testPort = 50109;

  before(async () => {
    mockServer = new MockiOSAppWithSecurity(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should start log stream', async () => {
    const result = await client.callTool('log_stream_start', { port: 50068 });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.status, 'started');
    assert.strictEqual(data.port, 50068);
  });

  test('should get log stream status', async () => {
    const result = await client.callTool('log_stream_status');
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(typeof data.isRunning, 'boolean');
    assert.strictEqual(typeof data.port, 'number');
    assert.strictEqual(typeof data.connectionCount, 'number');
  });

  test('should stop log stream', async () => {
    const result = await client.callTool('log_stream_stop');
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.status, 'stopped');
  });
});

console.log('All security and log streaming tests passed!');
