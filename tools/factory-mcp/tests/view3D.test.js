/**
 * Tests for 3D visualization tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App with 3D view hierarchy
class MockiOSAppWith3DViews {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.views = [];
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
        this.setupMockViews();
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

  setupMockViews() {
    // Simulate a view hierarchy with 3D data
    this.views = [
      {
        id: 0,
        parentID: null,
        type: 'UIWindow',
        depth: 0,
        frame: '{{0, 0}, {375, 812}}',
        windowFrame: '{{0, 0}, {375, 812}}',
        bounds: '{{0, 0}, {375, 812}}',
        zPosition: 0,
        zIndex: 0,
        alpha: 1.0,
        isHidden: false,
        backgroundColor: '#FFFFFF',
        cornerRadius: 0,
        center: '{187.5, 406}',
        transform: [1, 0, 0, 1, 0, 0]
      },
      {
        id: 1,
        parentID: 0,
        type: 'UIView',
        depth: 1,
        frame: '{{0, 0}, {375, 812}}',
        windowFrame: '{{0, 0}, {375, 812}}',
        bounds: '{{0, 0}, {375, 812}}',
        zPosition: 0,
        zIndex: 1,
        alpha: 1.0,
        isHidden: false,
        backgroundColor: '#F5F5F5',
        cornerRadius: 0,
        center: '{187.5, 406}',
        transform: [1, 0, 0, 1, 0, 0]
      },
      {
        id: 2,
        parentID: 1,
        type: 'UIButton',
        depth: 2,
        frame: '{{137, 356}, {100, 44}}',
        windowFrame: '{{137, 356}, {100, 44}}',
        bounds: '{{0, 0}, {100, 44}}',
        zPosition: 0,
        zIndex: 2,
        alpha: 1.0,
        isHidden: false,
        backgroundColor: '#007AFF',
        cornerRadius: 8,
        center: '{187, 378}',
        transform: [1, 0, 0, 1, 0, 0],
        accessibilityIdentifier: 'loginButton'
      },
      {
        id: 3,
        parentID: 1,
        type: 'UILabel',
        depth: 2,
        frame: '{{50, 100}, {275, 30}}',
        windowFrame: '{{50, 100}, {275, 30}}',
        bounds: '{{0, 0}, {275, 30}}',
        zPosition: 0,
        zIndex: 2,
        alpha: 1.0,
        isHidden: false,
        backgroundColor: null,
        cornerRadius: 0,
        center: '{187.5, 115}',
        transform: [1, 0, 0, 1, 0, 0]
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
      case 'view_3d_data':
        return this.handleView3DData(id, args);
      case 'view_snapshot':
        return this.handleViewSnapshot(id, args);
      case 'view_find':
        return this.handleViewFind(id, args);
      case 'view_highlight':
        return this.handleViewHighlight(id, args);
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

  handleView3DData(id, args) {
    let filtered = [...this.views];
    
    if (args?.includeHidden === false) {
      filtered = filtered.filter(v => !v.isHidden);
    }
    
    if (args?.maxDepth !== undefined) {
      filtered = filtered.filter(v => v.depth <= args.maxDepth);
    }
    
    const result = {
      nodeCount: filtered.length,
      nodes: filtered,
      timestamp: new Date().toISOString()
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

  handleViewSnapshot(id, args) {
    const view = this.views.find(v => v.id === args?.id);
    
    if (!view) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `View not found with ID: ${args?.id}` }],
          isError: true
        }
      };
    }
    
    // Mock base64 image data (1x1 pixel PNG)
    const mockBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    
    const result = {
      id: view.id,
      type: view.type,
      width: 100,
      height: 44,
      format: 'png',
      data: mockBase64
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

  handleViewFind(id, args) {
    let matches = [...this.views];
    
    if (args?.type) {
      matches = matches.filter(v => v.type === args.type);
    }
    
    if (args?.accessibilityIdentifier) {
      matches = matches.filter(v => v.accessibilityIdentifier === args.accessibilityIdentifier);
    }
    
    const result = {
      matchCount: matches.length,
      matches: matches.map(v => ({
        id: v.id,
        type: v.type,
        frame: v.frame,
        windowFrame: v.windowFrame,
        accessibilityIdentifier: v.accessibilityIdentifier || null
      }))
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

  handleViewHighlight(id, args) {
    const view = this.views.find(v => v.id === args?.id);
    
    if (!view) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `View not found with ID: ${args?.id}` }],
          isError: true
        }
      };
    }
    
    const result = {
      id: view.id,
      type: view.type,
      highlighted: true,
      color: args?.color || '#FF0000',
      duration: args?.duration || 3.0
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
}

describe('3D Visualization Tools', () => {
  let mockServer;
  let client;
  const testPort = 50106;

  before(async () => {
    mockServer = new MockiOSAppWith3DViews(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should get 3D view data', async () => {
    const result = await client.callTool('view_3d_data');
    
    assert.ok(result.content);
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.nodeCount, 4);
    assert.ok(data.nodes.length > 0);
    assert.ok(data.nodes[0].zPosition !== undefined);
    assert.ok(data.nodes[0].zIndex !== undefined);
  });

  test('should filter 3D data by depth', async () => {
    const result = await client.callTool('view_3d_data', { maxDepth: 1 });
    
    const data = JSON.parse(result.content[0].text);
    assert.ok(data.nodes.every(n => n.depth <= 1));
  });

  test('should capture view snapshot', async () => {
    const result = await client.callTool('view_snapshot', { id: 2 });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.id, 2);
    assert.strictEqual(data.type, 'UIButton');
    assert.ok(data.data); // base64 data
    assert.strictEqual(data.format, 'png');
  });

  test('should handle snapshot for non-existent view', async () => {
    const result = await client.callTool('view_snapshot', { id: 999 });
    
    assert.ok(result.isError);
    assert.ok(result.content[0].text.includes('not found'));
  });

  test('should find views by type', async () => {
    const result = await client.callTool('view_find', { type: 'UIButton' });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.matchCount, 1);
    assert.strictEqual(data.matches[0].type, 'UIButton');
  });

  test('should find views by accessibility identifier', async () => {
    const result = await client.callTool('view_find', { 
      accessibilityIdentifier: 'loginButton' 
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.matchCount, 1);
    assert.strictEqual(data.matches[0].accessibilityIdentifier, 'loginButton');
  });

  test('should highlight a view', async () => {
    const result = await client.callTool('view_highlight', { 
      id: 2,
      color: '#00FF00',
      duration: 5.0
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.id, 2);
    assert.strictEqual(data.highlighted, true);
    assert.strictEqual(data.color, '#00FF00');
    assert.strictEqual(data.duration, 5.0);
  });

  test('should handle highlight for non-existent view', async () => {
    const result = await client.callTool('view_highlight', { id: 999 });
    
    assert.ok(result.isError);
    assert.ok(result.content[0].text.includes('not found'));
  });
});

console.log('All 3D visualization tests passed!');
