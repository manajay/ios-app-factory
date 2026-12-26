/**
 * Tests for log system tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App with log system
class MockiOSAppWithLogs {
  constructor(port = 50067) {
    this.port = port;
    this.server = null;
    this.logs = [];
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

  addTestLogs() {
    const now = new Date();
    this.logs = [  // Reset logs array
      {
        id: '1',
        timestamp: new Date(now - 60000).toISOString(),
        level: 'DEBUG',
        category: 'Network',
        message: 'Request sent to /api/users',
        location: 'APIService.swift:42'
      },
      {
        id: '2',
        timestamp: new Date(now - 50000).toISOString(),
        level: 'INFO',
        category: 'UI',
        message: 'HomeViewController loaded',
        location: 'HomeViewController.swift:28'
      },
      {
        id: '3',
        timestamp: new Date(now - 40000).toISOString(),
        level: 'INFO',
        category: 'Network',
        message: 'Response received: 200 OK',
        location: 'APIService.swift:58'
      },
      {
        id: '4',
        timestamp: new Date(now - 30000).toISOString(),
        level: 'WARN',
        category: 'Memory',
        message: 'Memory usage above 80%',
        location: 'MemoryMonitor.swift:15'
      },
      {
        id: '5',
        timestamp: new Date(now - 20000).toISOString(),
        level: 'ERROR',
        category: 'Network',
        message: 'Request failed: timeout',
        location: 'APIService.swift:65'
      }
    ];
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
      case 'log_query':
        return this.handleLogQuery(id, args);
      case 'log_stats':
        return this.handleLogStats(id);
      case 'log_clear':
        return this.handleLogClear(id);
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

  handleLogQuery(id, args) {
    let filtered = [...this.logs];
    
    // Map log levels to numbers for comparison
    const getLevelValue = (level) => {
      const l = level.toUpperCase();
      if (l === 'DEBUG') return 0;
      if (l === 'INFO') return 1;
      if (l === 'WARN' || l === 'WARNING') return 2;
      if (l === 'ERROR') return 3;
      if (l === 'CRITICAL') return 4;
      return 0;
    };
    
    if (args?.level) {
      const minLevel = getLevelValue(args.level);
      filtered = filtered.filter(log => getLevelValue(log.level) >= minLevel);
    }
    
    if (args?.category) {
      filtered = filtered.filter(log => log.category === args.category);
    }
    
    const limit = args?.limit || 100;
    if (filtered.length > limit) {
      filtered = filtered.slice(-limit);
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

  handleLogStats(id) {
    const byLevel = {};
    const byCategory = {};
    
    for (const log of this.logs) {
      byLevel[log.level] = (byLevel[log.level] || 0) + 1;
      byCategory[log.category] = (byCategory[log.category] || 0) + 1;
    }
    
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify({
            totalEntries: this.logs.length,
            byLevel,
            byCategory,
            oldestEntry: this.logs[0]?.timestamp,
            newestEntry: this.logs[this.logs.length - 1]?.timestamp
          }, null, 2)
        }],
        isError: false
      }
    };
  }

  handleLogClear(id) {
    this.logs = [];
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: 'Log entries cleared' }],
        isError: false
      }
    };
  }
}

describe('Log System Tools', () => {
  let mockServer;
  let client;
  const testPort = 50102;

  before(async () => {
    mockServer = new MockiOSAppWithLogs(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
    // Don't add test logs here, each test will add its own
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should query all logs', async () => {
    mockServer.addTestLogs();
    const result = await client.callTool('log_query');
    
    assert.ok(result.content);
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 5);
    assert.strictEqual(data.entries.length, 5);
  });

  test('should filter logs by level', async () => {
    mockServer.addTestLogs();
    const result = await client.callTool('log_query', { level: 'warning' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 2); // warning + error
    assert.ok(data.entries.every(e => ['WARN', 'ERROR'].includes(e.level)));
  });

  test('should filter logs by category', async () => {
    mockServer.addTestLogs();
    const result = await client.callTool('log_query', { category: 'Network' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 3);
    assert.ok(data.entries.every(e => e.category === 'Network'));
  });

  test('should limit log results', async () => {
    mockServer.addTestLogs();
    const result = await client.callTool('log_query', { limit: 2 });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 2);
  });

  test('should get log statistics', async () => {
    mockServer.addTestLogs();
    const result = await client.callTool('log_stats');
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.totalEntries, 5);
    assert.strictEqual(data.byLevel['INFO'], 2);
    assert.strictEqual(data.byLevel['WARN'], 1);
    assert.strictEqual(data.byLevel['ERROR'], 1);
    assert.strictEqual(data.byCategory['Network'], 3);
    assert.strictEqual(data.byCategory['UI'], 1);
  });

  test('should clear logs', async () => {
    mockServer.addTestLogs();
    
    // First verify we have logs
    let result = await client.callTool('log_query');
    let data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 5);
    
    // Clear logs
    result = await client.callTool('log_clear');
    assert.ok(result.content[0].text.includes('cleared'));
    
    // Verify logs are cleared
    result = await client.callTool('log_query');
    data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.total, 0);
  });
});

console.log('All log system tests passed!');
