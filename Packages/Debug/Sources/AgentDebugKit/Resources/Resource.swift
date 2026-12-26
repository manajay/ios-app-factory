// Resource.swift
// MCP Resource Protocol and Registry

import Foundation

/// Protocol for MCP resources
public protocol MCPResourceHandler: AnyObject {
    /// Resource definition
    var definition: MCPResource { get }
    
    /// Read the resource content
    func read() -> MCPResourceContent?
    
    /// Whether this resource supports subscriptions
    var subscribable: Bool { get }
}

/// Registry for MCP resources
public final class MCPResourceRegistry {
    
    private var resources: [String: MCPResourceHandler] = [:]
    private var subscriptions: [String: Set<SubscriptionCallback>] = [:]
    
    public typealias SubscriptionCallback = (MCPResourceContent) -> Void
    
    public init() {}
    
    /// Register a resource
    public func register(_ handler: MCPResourceHandler) {
        resources[handler.definition.uri] = handler
    }
    
    /// Unregister a resource
    public func unregister(uri: String) {
        resources.removeValue(forKey: uri)
        subscriptions.removeValue(forKey: uri)
    }
    
    /// Get all registered resources
    public func listResources() -> [MCPResource] {
        return resources.values.map { $0.definition }.sorted { $0.uri < $1.uri }
    }
    
    /// Read a resource by URI
    public func read(uri: String) -> MCPResourceContent? {
        return resources[uri]?.read()
    }
    
    /// Subscribe to resource changes
    public func subscribe(uri: String, callback: @escaping SubscriptionCallback) -> Bool {
        guard let handler = resources[uri], handler.subscribable else {
            return false
        }
        
        if subscriptions[uri] == nil {
            subscriptions[uri] = []
        }
        subscriptions[uri]?.insert(callback)
        return true
    }
    
    /// Notify subscribers of resource change
    public func notifyChange(uri: String) {
        guard let content = read(uri: uri),
              let callbacks = subscriptions[uri] else {
            return
        }
        
        for callback in callbacks {
            callback(content)
        }
    }
}

// Make SubscriptionCallback hashable for Set storage
extension MCPResourceRegistry.SubscriptionCallback: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self as AnyObject))
    }
    
    public static func == (lhs: MCPResourceRegistry.SubscriptionCallback, rhs: MCPResourceRegistry.SubscriptionCallback) -> Bool {
        return ObjectIdentifier(lhs as AnyObject) == ObjectIdentifier(rhs as AnyObject)
    }
}
