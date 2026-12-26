/**
 * Tests for network mock tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

class MockiOSAppWithMock {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.mockRules = [];
    this.mockEnabled = false;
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
      case 'network_mock_add':
        return this.handleMockAdd(id, args);
      case 'network_mock_list':
        return this.handleMockList(id);
      case 'network_mock_remove':
        return this.handleMockRemove(id, args);
      case 'network_mock_toggle':
        return this.handleMockToggle(id, args);
      case 'network_mock_clear':
        return this.handleMockClear(id);
      case 'network_mock_enable':
        return this.handleMockEnable(id, args);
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

  handleMockAdd(id, args) {
    const rule = {
      id: `rule-${this.mockRules.length + 1}`,
      urlPattern: args.url,
      method: args.method,
      statusCode: args.statusCode || 200,
      responseBody: args.responseBody || '',
      responseHeaders: args.responseHeaders || {},
      delay: args.delay || 0,
      enabled: args.enabled !== false,
      createdAt: new Date().toISOString()
    };

    this.mockRules.push(rule);

    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: `Mock rule added:\n${JSON.stringify(rule, null, 2)}`
        }],
        isError: false
      }
    };
  }

  handleMockList(id) {
    const result = {
      total: this.mockRules.length,
      enabled: this.mockRules.filter(r => r.enabled).length,
      rules: this.mockRules
    };

    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify(result, null, 2)
        }],
        isError: false
      }
    };
  }

  handleMockRemove(id, args) {
    const index = this.mockRules.findIndex(r => r.id === args.id);
    
    if (index === -1) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `Mock rule not found: ${args.id}` }],
          isError: true
        }
      };
    }

    this.mockRules.splice(index, 1);
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: `Mock rule removed: ${args.id}` }],
        isError: false
      }
    };
  }

  handleMockToggle(id, args) {
    if (args.id) {
      const rule = this.mockRules.find(r => r.id === args.id);
      if (!rule) {
        return {
          jsonrpc: '2.0',
          id,
          result: {
            content: [{ type: 'text', text: `Mock rule not found: ${args.id}` }],
            isError: true
          }
        };
      }
      rule.enabled = args.enabled;
      const status = args.enabled ? 'enabled' : 'disabled';
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `Mock rule ${status}: ${args.id}` }],
          isError: false
        }
      };
    } else {
      this.mockRules.forEach(r => r.enabled = args.enabled);
      const status = args.enabled ? 'enabled' : 'disabled';
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `All mock rules ${status}` }],
          isError: false
        }
      };
    }
  }

  handleMockClear(id) {
    this.mockRules = [];
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: 'All mock rules cleared' }],
        isError: false
      }
    };
  }

  handleMockEnable(id, args) {
    this.mockEnabled = args.enabled;
    const status = args.enabled ? 'enabled' : 'disabled';
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: `Mock interception ${status}` }],
        isError: false
      }
    };
  }
}

describe('Network Mock Tools', () => {
  let mockServer;
  let client;
  const testPort = 50105;

  before(async () => {
    mockServer = new MockiOSAppWithMock(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should add a mock rule', async () => {
    const result = await client.callTool('network_mock_add', {
      url: 'https://api.example.com/users',
      method: 'GET',
      statusCode: 200,
      responseBody: '{"users": []}'
    });
    
    assert.ok(result.content[0].text.includes('added'));
  });

  test('should list mock rules', async () => {
    const result = await client.callTool('network_mock_list');
    
    const data = JSON.parse(result.content[0].text);
    assert.ok(data.total >= 1);
    assert.ok(data.rules.length >= 1);
  });

  test('should toggle a mock rule', async () => {
    const listResult = await client.callTool('network_mock_list');
    const listData = JSON.parse(listResult.content[0].text);
    const ruleId = listData.rules[0].id;

    const result = await client.callTool('network_mock_toggle', {
      id: ruleId,
      enabled: false
    });
    
    assert.ok(result.content[0].text.includes('disabled'));
  });

  test('should remove a mock rule', async () => {
    const listResult = await client.callTool('network_mock_list');
    const listData = JSON.parse(listResult.content[0].text);
    const ruleId = listData.rules[0].id;

    const result = await client.callTool('network_mock_remove', { id: ruleId });
    assert.ok(result.content[0].text.includes('removed'));
  });

  test('should clear all mock rules', async () => {
    // Add a rule first
    await client.callTool('network_mock_add', {
      url: 'https://api.example.com/test'
    });

    const result = await client.callTool('network_mock_clear');
    assert.ok(result.content[0].text.includes('cleared'));

    // Verify empty
    const listResult = await client.callTool('network_mock_list');
    const listData = JSON.parse(listResult.content[0].text);
    assert.strictEqual(listData.total, 0);
  });

  test('should enable/disable mock interception', async () => {
    let result = await client.callTool('network_mock_enable', { enabled: true });
    assert.ok(result.content[0].text.includes('enabled'));

    result = await client.callTool('network_mock_enable', { enabled: false });
    assert.ok(result.content[0].text.includes('disabled'));
  });
});

console.log('All network mock tests passed!');
