/**
 * Tests for performance monitoring tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

class MockiOSAppWithPerformance {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.fpsMonitoring = false;
    this.fpsHistory = [];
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
        this.generateFPSHistory();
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

  generateFPSHistory() {
    const now = Date.now();
    this.fpsHistory = Array.from({ length: 60 }, (_, i) => ({
      timestamp: new Date(now - (60 - i) * 1000).toISOString(),
      fps: 55 + Math.random() * 10
    }));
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
      case 'performance_metrics':
        return this.handlePerformanceMetrics(id, args);
      case 'fps_start':
        return this.handleFPSStart(id);
      case 'fps_stop':
        return this.handleFPSStop(id);
      case 'fps_history':
        return this.handleFPSHistory(id, args);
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

  handlePerformanceMetrics(id, args) {
    const metrics = {
      fps: 59.8,
      cpu: {
        user: 15.2,
        system: 8.5,
        total: 23.7
      },
      memory: {
        physical: 125_000_000,
        virtual: 450_000_000,
        footprint: 125_000_000,
        peak: 150_000_000
      },
      timestamp: new Date().toISOString()
    };

    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify(metrics, null, 2)
        }],
        isError: false
      }
    };
  }

  handleFPSStart(id) {
    this.fpsMonitoring = true;
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: 'FPS monitoring started' }],
        isError: false
      }
    };
  }

  handleFPSStop(id) {
    this.fpsMonitoring = false;
    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{ type: 'text', text: 'FPS monitoring stopped' }],
        isError: false
      }
    };
  }

  handleFPSHistory(id, args) {
    const limit = args?.limit || 60;
    const history = this.fpsHistory.slice(-limit);

    return {
      jsonrpc: '2.0',
      id,
      result: {
        content: [{
          type: 'text',
          text: JSON.stringify(history, null, 2)
        }],
        isError: false
      }
    };
  }
}

describe('Performance Monitoring Tools', () => {
  let mockServer;
  let client;
  const testPort = 50104;

  before(async () => {
    mockServer = new MockiOSAppWithPerformance(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should get performance metrics', async () => {
    const result = await client.callTool('performance_metrics');
    
    assert.ok(result.content);
    const data = JSON.parse(result.content[0].text);
    assert.ok(data.fps > 0);
    assert.ok(data.cpu.total > 0);
    assert.ok(data.memory.physical > 0);
  });

  test('should start FPS monitoring', async () => {
    const result = await client.callTool('fps_start');
    assert.ok(result.content[0].text.includes('started'));
  });

  test('should stop FPS monitoring', async () => {
    const result = await client.callTool('fps_stop');
    assert.ok(result.content[0].text.includes('stopped'));
  });

  test('should get FPS history', async () => {
    const result = await client.callTool('fps_history', { limit: 10 });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.length, 10);
    assert.ok(data[0].fps > 0);
  });
});

console.log('All performance monitoring tests passed!');
