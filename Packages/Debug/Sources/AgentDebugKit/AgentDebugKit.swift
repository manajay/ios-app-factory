// AgentDebugKit.swift
// Main entry point for the Agent Debug Kit
//
// Usage:
//   import AgentDebugKit
//
//   #if DEBUG
//   AgentDebugKit.shared.start()
//   #endif

import Foundation
import NetworkInspector

/// Agent Debug Kit - MCP server for iOS app runtime inspection
public final class AgentDebugKit {
    
    /// Shared instance
    public static let shared = AgentDebugKit()
    
    /// MCP Server
    public let server: MCPServer
    
    /// HTTP Server
    private var httpServer: HTTPServer?
    
    /// Server port
    public let port: UInt16
    
    /// Whether the server is running
    public private(set) var isRunning = false
    
    private init(port: UInt16 = 50067) {
        self.port = port
        self.server = MCPServer()
        
        // Register built-in tools
        registerBuiltinTools()
        
        // Register built-in resources
        registerBuiltinResources()
    }
    
    /// Start the debug server
    public func start() {
        guard !isRunning else { return }
        
        #if DEBUG
        // Enable network inspection
        NetworkInspector.shared.enable()
        
        httpServer = HTTPServer(port: port) { [weak self] request in
            return self?.server.handleRequest(request) ?? HTTPResponse.error(500, "Server not initialized")
        }
        
        do {
            try httpServer?.start()
            isRunning = true
            log("AgentDebugKit started on http://127.0.0.1:\(port)")
            log("Available tools: \(server.tools.listTools().map { $0.name }.joined(separator: ", "))")
        } catch {
            log("Failed to start server: \(error)")
        }
        #else
        log("AgentDebugKit is only available in DEBUG builds")
        #endif
    }
    
    /// Stop the debug server
    public func stop() {
        httpServer?.stop()
        httpServer = nil
        isRunning = false
        log("AgentDebugKit stopped")
    }
    
    /// Register a custom tool
    public func registerTool(_ handler: MCPToolHandler) {
        server.registerTool(handler)
    }
    
    /// Register a custom resource
    public func registerResource(_ handler: MCPResourceHandler) {
        server.registerResource(handler)
    }
    
    // MARK: - Private
    
    private func registerBuiltinTools() {
        server.registerTool(AppStatusTool())
        server.registerTool(AppMemoryTool())
        server.registerTool(ViewHierarchyTool())
        server.registerTool(ScreenshotTool())
        server.registerTool(LogQueryTool())
        server.registerTool(LogStatsTool())
        server.registerTool(LogClearTool())
        server.registerTool(NetworkQueryTool())
        server.registerTool(NetworkStatsTool())
        server.registerTool(NetworkDetailTool())
        server.registerTool(NetworkClearTool())
        server.registerTool(NetworkToggleTool())
        
        // Performance monitoring tools
        server.registerTool(PerformanceMetricsTool())
        server.registerTool(FPSStartTool())
        server.registerTool(FPSStopTool())
        server.registerTool(FPSHistoryTool())
        
        // Network mock tools
        server.registerTool(NetworkMockAddTool())
        server.registerTool(NetworkMockListTool())
        server.registerTool(NetworkMockRemoveTool())
        server.registerTool(NetworkMockToggleTool())
        server.registerTool(NetworkMockClearTool())
        server.registerTool(NetworkMockEnableTool())
        
        // 3D visualization tools
        server.registerTool(View3DDataTool())
        server.registerTool(ViewSnapshotTool())
        server.registerTool(ViewFindTool())
        server.registerTool(ViewHighlightTool())
        
        // View modification tools
        server.registerTool(ViewModifyTool())
        server.registerTool(ViewResetTool())
        server.registerTool(ViewAnimateTool())
        
        // Security tools
        server.registerTool(PermissionCheckTool())
        server.registerTool(PermissionPreflightTool())
        server.registerTool(SandboxValidateTool())
        server.registerTool(SandboxPathsTool())
        
        // Log streaming tools
        server.registerTool(LogStreamStartTool())
        server.registerTool(LogStreamStopTool())
        server.registerTool(LogStreamStatusTool())
    }
    
    private func registerBuiltinResources() {
        server.registerResource(AppInfoResource())
    }
    
    private func log(_ message: String) {
        #if DEBUG
        print("[AgentDebugKit] \(message)")
        #endif
    }
}

// MARK: - Convenience

extension AgentDebugKit {
    /// Start with default configuration (call in AppDelegate/SceneDelegate)
    @discardableResult
    public static func autoStart() -> AgentDebugKit {
        #if DEBUG
        shared.start()
        #endif
        return shared
    }
}
