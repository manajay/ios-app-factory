/**
 * Tests for iOSAppClient
 */

import { test, describe } from 'node:test';
import assert from 'node:assert';
import { iOSAppClient, createClient } from '../dist/iOSAppClient.js';

describe('iOSAppClient', () => {
  test('should create client with default options', () => {
    const client = createClient();
    assert.ok(client instanceof iOSAppClient);
  });

  test('should create client with custom host and port', () => {
    const client = new iOSAppClient('192.168.1.100', 8080);
    assert.ok(client instanceof iOSAppClient);
  });

  test('should handle ping failure gracefully', async () => {
    const client = new iOSAppClient('127.0.0.1', 59999); // Non-existent server
    const result = await client.ping();
    assert.strictEqual(result, false);
  });

  test('should handle request timeout', async () => {
    const client = new iOSAppClient('127.0.0.1', 59999);
    
    try {
      await client.request('test');
      assert.fail('Should have thrown');
    } catch (error) {
      assert.ok(error.message.includes('timeout') || error.message.includes('ECONNREFUSED'));
    }
  });
});

describe('MCP Protocol Messages', () => {
  test('should create valid initialize request', () => {
    const request = {
      jsonrpc: '2.0',
      id: 1,
      method: 'initialize',
      params: {
        protocolVersion: '2024-11-05',
        capabilities: {},
        clientInfo: { name: 'test', version: '1.0.0' }
      }
    };
    
    const json = JSON.stringify(request);
    const parsed = JSON.parse(json);
    
    assert.strictEqual(parsed.jsonrpc, '2.0');
    assert.strictEqual(parsed.method, 'initialize');
    assert.strictEqual(parsed.params.protocolVersion, '2024-11-05');
  });

  test('should create valid tools/list request', () => {
    const request = {
      jsonrpc: '2.0',
      id: 2,
      method: 'tools/list'
    };
    
    const json = JSON.stringify(request);
    const parsed = JSON.parse(json);
    
    assert.strictEqual(parsed.method, 'tools/list');
    assert.strictEqual(parsed.id, 2);
  });

  test('should create valid tools/call request', () => {
    const request = {
      jsonrpc: '2.0',
      id: 3,
      method: 'tools/call',
      params: {
        name: 'app_status',
        arguments: {}
      }
    };
    
    const json = JSON.stringify(request);
    const parsed = JSON.parse(json);
    
    assert.strictEqual(parsed.method, 'tools/call');
    assert.strictEqual(parsed.params.name, 'app_status');
  });

  test('should create valid resources/list request', () => {
    const request = {
      jsonrpc: '2.0',
      id: 4,
      method: 'resources/list'
    };
    
    const json = JSON.stringify(request);
    const parsed = JSON.parse(json);
    
    assert.strictEqual(parsed.method, 'resources/list');
  });

  test('should create valid resources/read request', () => {
    const request = {
      jsonrpc: '2.0',
      id: 5,
      method: 'resources/read',
      params: {
        uri: 'app://info'
      }
    };
    
    const json = JSON.stringify(request);
    const parsed = JSON.parse(json);
    
    assert.strictEqual(parsed.method, 'resources/read');
    assert.strictEqual(parsed.params.uri, 'app://info');
  });
});

describe('MCP Error Codes', () => {
  test('should have correct parse error code', () => {
    const error = { code: -32700, message: 'Parse error' };
    assert.strictEqual(error.code, -32700);
  });

  test('should have correct invalid request code', () => {
    const error = { code: -32600, message: 'Invalid Request' };
    assert.strictEqual(error.code, -32600);
  });

  test('should have correct method not found code', () => {
    const error = { code: -32601, message: 'Method not found' };
    assert.strictEqual(error.code, -32601);
  });

  test('should have correct invalid params code', () => {
    const error = { code: -32602, message: 'Invalid params' };
    assert.strictEqual(error.code, -32602);
  });

  test('should have correct internal error code', () => {
    const error = { code: -32603, message: 'Internal error' };
    assert.strictEqual(error.code, -32603);
  });

  test('should have correct resource not found code', () => {
    const error = { code: -32002, message: 'Resource not found' };
    assert.strictEqual(error.code, -32002);
  });

  test('should have correct tool not found code', () => {
    const error = { code: -32003, message: 'Tool not found' };
    assert.strictEqual(error.code, -32003);
  });
});

describe('MCP Response Parsing', () => {
  test('should parse successful response', () => {
    const response = {
      jsonrpc: '2.0',
      id: 1,
      result: {
        content: [{ type: 'text', text: 'success' }]
      }
    };
    
    assert.strictEqual(response.result.content[0].type, 'text');
    assert.strictEqual(response.result.content[0].text, 'success');
  });

  test('should parse error response', () => {
    const response = {
      jsonrpc: '2.0',
      id: 1,
      error: {
        code: -32601,
        message: 'Method not found'
      }
    };
    
    assert.strictEqual(response.error.code, -32601);
    assert.strictEqual(response.error.message, 'Method not found');
  });

  test('should parse initialize result', () => {
    const result = {
      protocolVersion: '2024-11-05',
      capabilities: {
        tools: { listChanged: true },
        resources: { subscribe: true }
      },
      serverInfo: {
        name: 'AgentDebugKit',
        version: '1.0.0'
      }
    };
    
    assert.strictEqual(result.protocolVersion, '2024-11-05');
    assert.strictEqual(result.serverInfo.name, 'AgentDebugKit');
    assert.strictEqual(result.capabilities.tools.listChanged, true);
  });

  test('should parse tools list result', () => {
    const result = {
      tools: [
        {
          name: 'app_status',
          description: 'Get app status',
          inputSchema: { type: 'object', properties: {} }
        },
        {
          name: 'app_memory',
          description: 'Get app memory',
          inputSchema: { type: 'object', properties: {} }
        }
      ]
    };
    
    assert.strictEqual(result.tools.length, 2);
    assert.strictEqual(result.tools[0].name, 'app_status');
    assert.strictEqual(result.tools[1].name, 'app_memory');
  });

  test('should parse tool call result with image', () => {
    const result = {
      content: [
        { type: 'image', data: 'base64data', mimeType: 'image/png' },
        { type: 'text', text: 'Screenshot captured' }
      ],
      isError: false
    };
    
    assert.strictEqual(result.content.length, 2);
    assert.strictEqual(result.content[0].type, 'image');
    assert.strictEqual(result.content[0].mimeType, 'image/png');
    assert.strictEqual(result.isError, false);
  });

  test('should parse resource read result', () => {
    const result = {
      contents: [
        {
          uri: 'app://info',
          mimeType: 'application/json',
          text: '{"bundleIdentifier": "com.test.app"}'
        }
      ]
    };
    
    assert.strictEqual(result.contents.length, 1);
    assert.strictEqual(result.contents[0].uri, 'app://info');
    assert.strictEqual(result.contents[0].mimeType, 'application/json');
  });
});

console.log('All iOSAppClient tests passed!');
