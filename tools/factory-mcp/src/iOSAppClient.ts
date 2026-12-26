#!/usr/bin/env node

/**
 * iOSAppClient - Connect to iOS App's AgentDebugKit via HTTP
 */

import http from 'http';

export class iOSAppClient {
  private host: string;
  private port: number;
  private requestId: number = 0;

  constructor(host: string = '127.0.0.1', port: number = 50067) {
    this.host = host;
    this.port = port;
  }

  /**
   * Send JSON-RPC request to iOS app
   */
  async request(method: string, params?: any): Promise<any> {
    return new Promise((resolve, reject) => {
      const body = JSON.stringify({
        jsonrpc: '2.0',
        id: ++this.requestId,
        method,
        params,
      });

      const options = {
        hostname: this.host,
        port: this.port,
        path: '/',
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(body),
        },
        timeout: 5000,
      };

      const req = http.request(options, (res) => {
        let data = '';
        res.on('data', (chunk) => (data += chunk));
        res.on('end', () => {
          try {
            const response = JSON.parse(data);
            if (response.error) {
              reject(new Error(response.error.message || 'Unknown error'));
            } else {
              resolve(response.result);
            }
          } catch (e) {
            reject(new Error(`Invalid JSON response: ${data}`));
          }
        });
      });

      req.on('error', (e) => reject(e));
      req.on('timeout', () => {
        req.destroy();
        reject(new Error('Request timeout'));
      });

      req.write(body);
      req.end();
    });
  }

  /**
   * Initialize connection
   */
  async initialize(): Promise<any> {
    return this.request('initialize', {
      protocolVersion: '2024-11-05',
      capabilities: {},
      clientInfo: { name: 'factory-mcp', version: '1.0.0' },
    });
  }

  /**
   * List available tools
   */
  async listTools(): Promise<any> {
    return this.request('tools/list');
  }

  /**
   * Call a tool
   */
  async callTool(name: string, args?: any): Promise<any> {
    return this.request('tools/call', { name, arguments: args });
  }

  /**
   * List available resources
   */
  async listResources(): Promise<any> {
    return this.request('resources/list');
  }

  /**
   * Read a resource
   */
  async readResource(uri: string): Promise<any> {
    return this.request('resources/read', { uri });
  }

  /**
   * Check if iOS app is reachable
   */
  async ping(): Promise<boolean> {
    try {
      await this.request('ping');
      return true;
    } catch {
      return false;
    }
  }
}

/**
 * Create client with auto-detection (simulator or real device via iproxy)
 */
export function createClient(): iOSAppClient {
  return new iOSAppClient('127.0.0.1', 50067);
}
