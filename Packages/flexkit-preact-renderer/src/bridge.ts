/**
 * Native Bridge - Communication between JS and Native
 */

export interface BridgeCommand {
  type: 'create' | 'update' | 'remove' | 'event';
  componentId: string;
  payload: any;
}

export interface BridgeEvent {
  type: string;
  componentId: string;
  data: any;
}

type EventHandler = (event: BridgeEvent) => void;

/**
 * NativeBridge handles communication between JS runtime and Native layer
 */
export class NativeBridge {
  private static instance: NativeBridge;
  private commandQueue: BridgeCommand[] = [];
  private eventHandlers: Map<string, EventHandler[]> = new Map();
  private isNativeAvailable = false;

  static getInstance(): NativeBridge {
    if (!NativeBridge.instance) {
      NativeBridge.instance = new NativeBridge();
    }
    return NativeBridge.instance;
  }

  /**
   * Check if native bridge is available
   */
  isAvailable(): boolean {
    return this.isNativeAvailable;
  }

  /**
   * Set native availability (called by native layer)
   */
  setNativeAvailable(available: boolean): void {
    this.isNativeAvailable = available;
  }

  /**
   * Send command to native layer
   */
  sendCommand(command: BridgeCommand): void {
    this.commandQueue.push(command);
    this.flush();
  }

  /**
   * Create a native component
   */
  createComponent(id: string, type: string, props: any): void {
    this.sendCommand({
      type: 'create',
      componentId: id,
      payload: { type, props }
    });
  }

  /**
   * Update a native component
   */
  updateComponent(id: string, props: any): void {
    this.sendCommand({
      type: 'update',
      componentId: id,
      payload: { props }
    });
  }

  /**
   * Remove a native component
   */
  removeComponent(id: string): void {
    this.sendCommand({
      type: 'remove',
      componentId: id,
      payload: {}
    });
  }

  /**
   * Subscribe to native events
   */
  on(eventType: string, handler: EventHandler): void {
    if (!this.eventHandlers.has(eventType)) {
      this.eventHandlers.set(eventType, []);
    }
    this.eventHandlers.get(eventType)!.push(handler);
  }

  /**
   * Unsubscribe from native events
   */
  off(eventType: string, handler: EventHandler): void {
    const handlers = this.eventHandlers.get(eventType);
    if (handlers) {
      const index = handlers.indexOf(handler);
      if (index > -1) {
        handlers.splice(index, 1);
      }
    }
  }

  /**
   * Handle event from native layer
   */
  handleNativeEvent(event: BridgeEvent): void {
    const handlers = this.eventHandlers.get(event.type);
    if (handlers) {
      handlers.forEach(handler => handler(event));
    }
  }

  /**
   * Flush command queue to native layer
   */
  private flush(): void {
    if (!this.isNativeAvailable || this.commandQueue.length === 0) {
      return;
    }

    // In real implementation, this would call native bridge
    // For now, we just log and clear the queue
    const commands = [...this.commandQueue];
    this.commandQueue = [];
    
    // Simulate native call
    if (typeof (globalThis as any).__flexkit_native_bridge !== 'undefined') {
      (globalThis as any).__flexkit_native_bridge(commands);
    }
  }

  /**
   * Get pending commands (for testing)
   */
  getPendingCommands(): BridgeCommand[] {
    return [...this.commandQueue];
  }

  /**
   * Clear all commands and handlers
   */
  reset(): void {
    this.commandQueue = [];
    this.eventHandlers.clear();
  }
}
