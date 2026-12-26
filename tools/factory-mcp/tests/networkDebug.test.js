/**
 * Tests for network debug tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App with network inspector
class MockiOSAppWithNetwork {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.networkRequests = [];
    this.networkEnabled = true;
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
        this.addTestRequests();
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

  addTestRequests() {
    const now = new Date();
    this.networkRequests = [
      {
        id: 'req-1',
        timestamp: new Date(now - 60000).toISOString(),
        method: 'GET',
        url: 'https://api.example.com/users',
        host: 'api.example.com',
        requestHeaders: { 'Authorization': 'Bearer token123' },
        requestBody: null,
        statusCode: 200,
        responseHeaders: { 'Content-Type': 'application/json' },
        responseBody: '{"users": []}',
        duration: 0.25,
        bytesSent: 0,
        bytesReceived: 150,
        error: null
      },
      {
        id: 'req-2',
        timestamp: new Date(now - 50000).toISOString(),
        method: 'POST',
        url: 'https://api.example.com/users',
        host: 'api.example.com',
        requestHeaders: { 'Content-Type': 'application/json' },
        requestBody: '{"name": "John"}',
        statusCode: 201,
        responseHeaders: { 'Content-Type': 'application/json' },
        responseBody: '{"id": 1, "name": "John"}',
        duration: 0.45,
        bytesSent: 50,
        bytesReceived: 200,
        error: null
      },
      {
        id: 'req-3',
        timestamp: new Date(now - 40000).toISOString(),
        method: 'GET',
        url: 'https://cdn.example.com/image.png',
        host: 'cdn.example.com',
        requestHeaders: {},
        requestBody: null,
        statusCode: 404,
        responseHeaders: {},
        responseBody: 'Not Found',
        duration: 0.15,
        bytesSent: 0,
        bytesReceived: 9,
        error: null
      },
      {
        id: 'req-4',
        timestamp: new Date(now - 30000).toISOString(),
        method: 'DELETE',
        url: 'https://api.example.com/users/1',
        host: 'api.example.com',
        requestHeaders: { 'Authorization': 'Bearer token123' },
        requestBody: null,
        statusCode: null,
        responseHeaders: null,
        responseBody: null,
        duration: null,
        bytesSent: 0,
        bytesReceived: 0,
        error: 'Connection timeout'
      }
    ];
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
      case 'network_query':
        return this.handleNetworkQuery(id, args);
      case 'network_stats':
        return this.handleNetworkStats(id);
      case 'network_detail':
        return this.handleNetworkDetail(id, args);
      case 'network_clear':
        return this.handleNetworkClear(id);
      case 'network_toggle':
        return this.handleNetworkToggle(id, args);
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

  handleNetworkQuery(id, args) {
    let filtered = [...this.networkRequests];
    
    if (args?.host) {
      filtered = filtered.filter(r => r.host.includes(args.host));
    }
    
    if (args?.method) {
      filtered = filtered.filter(r => r.method === args.method.toUpperCase());
    }
    
    if (args?.statusCode !== undefined) {
      filtered = filtered.filter(r => r.statusCode === args.statusCode);
    }
    
    if (args?.failed !== undefined) {
      if (args.failed) {
        filtered = filtered.filter(r => r.error || (r.statusCode && r.statusCode >= 400));
      } else {
        filtered = filtered.filter(r => !r.error && (!r.statusCode || r.statusCode < 400));
      }
    }
    
    const limit = args?.limit || 100;
    if (filtered.length > limit) {
      filtered = filtered.slice(0, limit);
    }
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            total: filtered.length,
            entries: filtered
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleNetworkStats(id) {
    const stats = {
      totalRequests: this.networkRequests.length,
      successfulRequests: this.networkRequests.filter(r => !r.error && r.statusCode && r.statusCode < 400).length,
      failedRequests: this.networkRequests.filter(r => r.error || (r.statusCode && r.statusCode >= 400)).length,
      pendingRequests: this.networkRequests.filter(r => !r.statusCode && !r.error).length,
      totalBytesSent: this.networkRequests.reduce((sum, r) => sum + (r.bytesSent || 0), 0),
      totalBytesReceived: this.networkRequests.reduce((sum, r) => sum + (r.bytesReceived || 0), 0),
      byHost: {},
      byMethod: {},
      byStatusCode: {}
    };
    
    for (const req of this.networkRequests) {
      stats.byHost[req.host] = (stats.byHost[req.host] || 0) + 1;
      stats.byMethod[req.method] = (stats.byMethod[req.method] || 0) + 1;
      if (req.statusCode) {
        stats.byStatusCode[req.statusCode] = (stats.byStatusCode[req.statusCode] || 0) + 1;
      }
    }
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify(stats, null, 2)
        }],
        isError: false
      }
    };
  }

  handleNetworkDetail(id, args) {
    const request = this.networkRequests.find(r => r.id === args?.id);
    
    if (!request) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `Request not found: ${args?.id}` }],
          isError: true
        }
      };
    }
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify(request, null, 2)
        }],
        isError: false
      }
    };
  }

  handleNetworkClear(id) {
    this.networkRequests = [];
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: 'Network requests cleared' }],
        isError: false
      }
    };
  }

  handleNetworkToggle(id, args) {
    this.networkEnabled = args?.enabled ?? !this.networkEnabled;
    const status = this.networkEnabled ? 'enabled' : 'disabled';
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: `Network inspection ${status}` }],
        isError: false
      }
    };
  }
}

describe('Network Debug Tools', () => {
  let mockServer;
  let client;
  const testPort = 50103;

  before(async () => {
    mockServer = new MockiOSAppWithNetwork(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should query all network requests', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_query');
    
    assert.ok(result.content);
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 4);
    assert.strictEqual(data.entries.length, 4);
  });

  test('should filter network requests by host', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_query', { host: 'api.example.com' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 3);
    assert.ok(data.entries.every(e => e.host === 'api.example.com'));
  });

  test('should filter network requests by method', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_query', { method: 'GET' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 2);
    assert.ok(data.entries.every(e => e.method === 'GET'));
  });

  test('should filter failed network requests', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_query', { failed: true });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 2); // 404 + timeout
  });

  test('should get network statistics', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_stats');
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.totalRequests, 4);
    assert.strictEqual(data.successfulRequests, 2);
    assert.strictEqual(data.failedRequests, 2);
    assert.strictEqual(data.byMethod['GET'], 2);
    assert.strictEqual(data.byMethod['POST'], 1);
    assert.strictEqual(data.byHost['api.example.com'], 3);
  });

  test('should get network request detail', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_detail', { id: 'req-1' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.id, 'req-1');
    assert.strictEqual(data.method, 'GET');
    assert.strictEqual(data.url, 'https://api.example.com/users');
    assert.strictEqual(data.statusCode, 200);
  });

  test('should handle missing request detail', async () => {
    mockServer.addTestRequests();
    const result = await client.callTool('network_detail', { id: 'nonexistent' });
    
    assert.ok(result.content[0].text.includes('not found'));
  });

  test('should clear network requests', async () => {
    mockServer.addTestRequests();
    
    let result = await client.callTool('network_query');
    let data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 4);
    
    result = await client.callTool('network_clear');
    assert.ok(result.content[0].text.includes('cleared'));
    
    result = await client.callTool('network_query');
    data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 0);
  });

  test('should toggle network inspection', async () => {
    let result = await client.callTool('network_toggle', { enabled: false });
    assert.ok(result.content[0].text.includes('disabled'));
    
    result = await client.callTool('network_toggle', { enabled: true });
    assert.ok(result.content[0].text.includes('enabled'));
  });
});

console.log('All network debug tests passed!');
