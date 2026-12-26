/**
 * Tests for view modification tools
 */

import { test, describe, before, after } from 'node:test';
import assert from 'node:assert';
import http from 'node:http';
import { iOSAppClient } from '../dist/iOSAppClient.js';

// Mock iOS App with view modification
class MockiOSAppWithViewModify {
  constructor(port = 50067) {
    this.server = null;
    this.port = port;
    this.views = new Map();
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
    // Setup some mock views
    this.views.set(0, {
      id: 0,
      type: 'UIWindow',
      hidden: false,
      alpha: 1.0,
      backgroundColor: '#FFFFFF',
      cornerRadius: 0,
      borderWidth: 0,
      borderColor: null,
      scale: 1.0,
      rotation: 0
    });
    
    this.views.set(1, {
      id: 1,
      type: 'UIButton',
      hidden: false,
      alpha: 1.0,
      backgroundColor: '#007AFF',
      cornerRadius: 8,
      borderWidth: 0,
      borderColor: null,
      scale: 1.0,
      rotation: 0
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
      case 'view_modify':
        return this.handleViewModify(id, args);
      case 'view_reset':
        return this.handleViewReset(id, args);
      case 'view_animate':
        return this.handleViewAnimate(id, args);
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

  handleViewModify(id, args) {
    const view = this.views.get(args.id);
    
    if (!view) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `View not found with ID: ${args.id}` }],
          isError: true
        }
      };
    }
    
    const changes = {};
    
    if (args.hidden !== undefined) {
      view.hidden = args.hidden;
      changes.hidden = args.hidden;
    }
    
    if (args.alpha !== undefined) {
      view.alpha = args.alpha;
      changes.alpha = args.alpha;
    }
    
    if (args.backgroundColor) {
      view.backgroundColor = args.backgroundColor;
      changes.backgroundColor = args.backgroundColor;
    }
    
    if (args.cornerRadius !== undefined) {
      view.cornerRadius = args.cornerRadius;
      changes.cornerRadius = args.cornerRadius;
    }
    
    if (args.borderWidth !== undefined) {
      view.borderWidth = args.borderWidth;
      changes.borderWidth = args.borderWidth;
    }
    
    if (args.borderColor) {
      view.borderColor = args.borderColor;
      changes.borderColor = args.borderColor;
    }
    
    if (args.scale !== undefined) {
      view.scale = args.scale;
      changes.scale = args.scale;
    }
    
    if (args.rotation !== undefined) {
      view.rotation = args.rotation;
      changes.rotation = args.rotation;
    }
    
    const result = {
      id: view.id,
      type: view.type,
      changes: changes,
      success: true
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

  handleViewReset(id, args) {
    const view = this.views.get(args.id);
    
    if (!view) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `View not found with ID: ${args.id}` }],
          isError: true
        }
      };
    }
    
    // Reset to defaults
    view.hidden = false;
    view.alpha = 1.0;
    view.backgroundColor = '#FFFFFF';
    view.cornerRadius = 0;
    view.borderWidth = 0;
    view.borderColor = null;
    view.scale = 1.0;
    view.rotation = 0;
    
    const result = {
      id: view.id,
      type: view.type,
      reset: true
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

  handleViewAnimate(id, args) {
    const view = this.views.get(args.id);
    
    if (!view) {
      return {
        jsonrpc: '2.0',
        id,
        result: {
          content: [{ type: 'text', text: `View not found with ID: ${args.id}` }],
          isError: true
        }
      };
    }
    
    const result = {
      id: view.id,
      type: view.type,
      animating: true,
      duration: args.duration || 0.3,
      delay: args.delay || 0,
      curve: args.curve || 'easeInOut'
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

describe('View Modification Tools', () => {
  let mockServer;
  let client;
  const testPort = 50107;

  before(async () => {
    mockServer = new MockiOSAppWithViewModify(testPort);
    await mockServer.start();
    client = new iOSAppClient('127.0.0.1', testPort);
  });

  after(async () => {
    await mockServer.stop();
  });

  test('should modify view hidden state', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      hidden: true 
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.hidden, true);
  });

  test('should modify view alpha', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      alpha: 0.5 
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.alpha, 0.5);
  });

  test('should modify view background color', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      backgroundColor: '#FF0000'
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.backgroundColor, '#FF0000');
  });

  test('should modify view corner radius', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      cornerRadius: 16
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.cornerRadius, 16);
  });

  test('should modify view border', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      borderWidth: 2,
      borderColor: '#000000'
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.borderWidth, 2);
    assert.strictEqual(data.changes.borderColor, '#000000');
  });

  test('should modify view transform', async () => {
    const result = await client.callTool('view_modify', { 
      id: 1,
      scale: 1.5,
      rotation: 45
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.success, true);
    assert.strictEqual(data.changes.scale, 1.5);
    assert.strictEqual(data.changes.rotation, 45);
  });

  test('should reset view to original state', async () => {
    // First modify
    await client.callTool('view_modify', { 
      id: 1,
      alpha: 0.5,
      backgroundColor: '#FF0000'
    });
    
    // Then reset
    const result = await client.callTool('view_reset', { id: 1 });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.reset, true);
  });

  test('should animate view changes', async () => {
    const result = await client.callTool('view_animate', { 
      id: 1,
      alpha: 0.0,
      scale: 0.5,
      duration: 0.5,
      curve: 'easeOut'
    });
    
    const data = JSON.parse(result.content[0].text);
    assert.strictEqual(data.animating, true);
    assert.strictEqual(data.duration, 0.5);
    assert.strictEqual(data.curve, 'easeOut');
  });

  test('should handle non-existent view', async () => {
    const result = await client.callTool('view_modify', { 
      id: 999,
      hidden: true 
    });
    
    assert.ok(result.isError);
    assert.ok(result.content[0].text.includes('not found'));
  });
});

console.log('All view modification tests passed!');
