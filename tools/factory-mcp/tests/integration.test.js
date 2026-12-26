/**
 * End-to-end integration tests
 * Simulates iOS App's AgentDebugKit MCP server
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App MCP Server
class MockiOSAppServer {
  constructor(port = 50067) {
    this.port = port;
    this.server = null;
  }

  start() {
    return new Promise((resolve) => {
      this.server = http.createServer((req, res) => {
        let body = '';
        req.on('data', chunk => body += chunk);
        req.on('end', () => {
          const request = JSON.parse(body);
          const response = this.handleRequest(request);
          
          res.writeHead(200, {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
          });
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
      case 'initialize':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            protocolVersion: '2024-11-05',
            capabilities: {
              tools: { listChanged: true },
              resources: { subscribe: true }
            },
            serverInfo: {
              name: 'AgentDebugKit',
              version: '1.0.0'
            }
          }
        };

      case 'tools/list':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            tools: [
              {
                name: 'app_status',
                description: 'Get app runtime status',
                inputSchema: { type: 'object', properties: {} }
              },
              {
                name: 'app_memory',
                description: 'Get app memory usage',
                inputSchema: { type: 'object', properties: {} }
              },
              {
                name: 'view_hierarchy',
                description: 'Capture view hierarchy',
                inputSchema: {
                  type: 'object',
                  properties: {
                    depth: { type: 'integer' },
                    includeHidden: { type: 'boolean' }
                  }
                }
              },
              {
                name: 'screenshot',
                description: 'Capture screenshot',
                inputSchema: {
                  type: 'object',
                  properties: {
                    format: { type: 'string', enum: ['png', 'jpeg'] },
                    quality: { type: 'number' }
                  }
                }
              }
            ]
          }
        };

      case 'tools/call':
        return this.handleToolCall(id, params);

      case 'resources/list':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            resources: [
              {
                uri: 'app://info',
                name: 'App Info',
                description: 'Application information',
                mimeType: 'application/json'
              }
            ]
          }
        };

      case 'resources/read':
        return this.handleResourceRead(id, params);

      case 'ping':
        return {
          jsonrpc: '2.0',
          id,
          result: {}
        };

      default:
        return {
          jsonrpc: '2.0',
          id,
          error: {
            code: -32601,
            message: `Method not found: ${method}`
          }
        };
    }
  }

  handleToolCall(id, params) {
    const { name, arguments: args } = params;

    switch (name) {
      case 'app_status':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [{
              type: 'text',
              text: JSON.stringify({
                applicationState: 'active',
                sceneActivationState: 'foregroundActive',
                processName: 'TestApp',
                osVersion: '17.0.0',
                uptime: 12345.67,
                thermalState: 'nominal',
                isLowPowerModeEnabled: false
              }, null, 2)
            }],
            isError: false
          }
        };

      case 'app_memory':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [{
              type: 'text',
              text: JSON.stringify({
                physical_footprint: '45.2 MB',
                physical_footprint_bytes: 47400000,
                virtual_size: '1.2 GB',
                resident_size: '80.5 MB',
                dirty_size: '25.3 MB',
                physical_memory: '6 GB',
                memory_usage_ratio: 0.45
              }, null, 2)
            }],
            isError: false
          }
        };

      case 'view_hierarchy':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [{
              type: 'text',
              text: JSON.stringify({
                windows: [{
                  type: 'UIWindow',
                  frame: '{{0, 0}, {390, 844}}',
                  subviews: [{
                    type: 'UIView',
                    frame: '{{0, 0}, {390, 844}}'
                  }]
                }],
                viewControllerStack: [{
                  type: 'UITabBarController',
                  selectedIndex: 0
                }, {
                  type: 'UINavigationController',
                  viewControllers: ['HomeViewController']
                }, {
                  type: 'HomeViewController',
                  title: 'Home'
                }]
              }, null, 2)
            }],
            isError: false
          }
        };

      case 'screenshot':
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [
              {
                type: 'image',
                data: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
                mimeType: 'image/png'
              },
              {
                type: 'text',
                text: 'Screenshot captured: 1234 bytes, format: png'
              }
            ],
            isError: false
          }
        };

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

  handleResourceRead(id, params) {
    const { uri } = params;

    if (uri === 'app://info') {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          contents: [{
            uri: 'app://info',
            mimeType: 'application/json',
            text: JSON.stringify({
              bundleIdentifier: 'com.test.app',
              displayName: 'TestApp',
              version: '1.0.0',
              build: '1',
              deviceName: 'iPhone 15 Pro',
              systemVersion: '17.0',
              processName: 'TestApp'
            }, null, 2)
          }]
        }
      };
    }

    return {
      jsonrpc: '2.0',
      id,
      error: {
        code: -32002,
        message: `Resource not found: ${uri}`
      }
    };
  }
}

describe('End-to-End Integration', () => {
  let mockServer;
  let client;
  const testPort = 50100;

  before(async () => {
    mockServer = new MockiOSAppServer(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should ping successfully', async () => {
    const reachable = await client.ping();
    assert.strictEqual(reachable, true);
  });

  test('should initialize connection', async () => {
    const result = await client.initialize();
    
    assert.strictEqual(result.protocolVersion, '2024-11-05');
    assert.strictEqual(result.serverInfo.name, 'AgentDebugKit');
    assert.ok(result.capabilities.tools);
    assert.ok(result.capabilities.resources);
  });

  test('should list tools', async () => {
    const result = await client.listTools();
    
    assert.ok(result.tools);
    assert.strictEqual(result.tools.length, 4);
    
    const toolNames = result.tools.map(t => t.name);
    assert.ok(toolNames.includes('app_status'));
    assert.ok(toolNames.includes('app_memory'));
    assert.ok(toolNames.includes('view_hierarchy'));
    assert.ok(toolNames.includes('screenshot'));
  });

  test('should call app_status tool', async () => {
    const result = await client.callTool('app_status');
    
    assert.ok(result.content);
    assert.strictEqual(result.content[0].type, 'text');
    
    const status = JSON.parse(result.content[0].text);
    assert.strictEqual(status.applicationState, 'active');
    assert.strictEqual(status.processName, 'TestApp');
  });

  test('should call app_memory tool', async () => {
    const result = await client.callTool('app_memory');
    
    assert.ok(result.content);
    const memory = JSON.parse(result.content[0].text);
    assert.ok(memory.physical_footprint);
    assert.ok(memory.physical_footprint_bytes > 0);
  });

  test('should call view_hierarchy tool', async () => {
    const result = await client.callTool('view_hierarchy');
    
    assert.ok(result.content);
    const hierarchy = JSON.parse(result.content[0].text);
    assert.ok(hierarchy.windows);
    assert.ok(hierarchy.viewControllerStack);
  });

  test('should call screenshot tool', async () => {
    const result = await client.callTool('screenshot', { format: 'png' });
    
    assert.ok(result.content);
    assert.strictEqual(result.content[0].type, 'image');
    assert.strictEqual(result.content[0].mimeType, 'image/png');
    assert.ok(result.content[0].data);
  });

  test('should list resources', async () => {
    const result = await client.listResources();
    
    assert.ok(result.resources);
    assert.strictEqual(result.resources.length, 1);
    assert.strictEqual(result.resources[0].uri, 'app://info');
  });

  test('should read app info resource', async () => {
    const result = await client.readResource('app://info');
    
    assert.ok(result.contents);
    assert.strictEqual(result.contents[0].uri, 'app://info');
    
    const info = JSON.parse(result.contents[0].text);
    assert.strictEqual(info.bundleIdentifier, 'com.test.app');
    assert.strictEqual(info.displayName, 'TestApp');
  });

  test('should handle unknown tool', async () => {
    const result = await client.callTool('unknown_tool');
    
    assert.strictEqual(result.isError, true);
  });

  test('should handle unknown resource', async () => {
    try {
      await client.readResource('unknown://resource');
      assert.fail('Should have thrown');
    } catch (error) {
      assert.ok(error.message.includes('not found'));
    }
  });
});

describe('Full Protocol Flow', () => {
  let mockServer;
  let client;
  const testPort = 50101;

  before(async () => {
    mockServer = new MockiOSAppServer(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should complete full protocol flow', async () => {
    // 1. Initialize
    const initResult = await client.initialize();
    assert.strictEqual(initResult.protocolVersion, '2024-11-05');

    // 2. List tools
    const toolsResult = await client.listTools();
    assert.ok(toolsResult.tools.length > 0);

    // 3. Call a tool
    const statusResult = await client.callTool('app_status');
    assert.ok(statusResult.content);

    // 4. List resources
    const resourcesResult = await client.listResources();
    assert.ok(resourcesResult.resources.length > 0);

    // 5. Read a resource
    const infoResult = await client.readResource('app://info');
    assert.ok(infoResult.contents);
  });
});

console.log('All end-to-end integration tests passed!');
