// AppStatusTool.swift
// Get app runtime status

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Tool: Get app runtime status
public final class AppStatusTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "app_status",
            description: "Get the current app runtime status including active scene, background state, memory warnings, etc.",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        var status: [String: MCPValue] = [:]
        
        #if canImport(UIKit)
        // App state
        let app = UIApplication.shared
        status["applicationState"] = .string(applicationStateString(app.applicationState))
        status["isIdleTimerDisabled"] = .bool(app.isIdleTimerDisabled)
        
        // Active scene info
        if let scene = app.connectedScenes.first as? UIWindowScene {
            status["sceneActivationState"] = .string(sceneActivationStateString(scene.activationState))
            status["interfaceOrientation"] = .string(interfaceOrientationString(scene.interfaceOrientation))
            
            if let window = scene.windows.first {
                status["rootViewController"] = .string(String(describing: type(of: window.rootViewController)))
                status["windowFrame"] = .string("\(window.frame)")
            }
        }
        #endif
        
        // Process info
        let process = ProcessInfo.processInfo
        status["processName"] = .string(process.processName)
        status["systemName"] = .string(process.operatingSystemVersionString)
        
        let version = ProcessInfo.processInfo.operatingSystemVersion
        status["osVersion"] = .string("\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)")
        
        // Uptime
        status["uptime"] = .double(process.systemUptime)
        
        // Thermal state
        #if canImport(UIKit)
        status["thermalState"] = .string(thermalStateString(process.thermalState))
        status["isLowPowerModeEnabled"] = .bool(process.isLowPowerModeEnabled)
        #endif
        
        return MCPToolResult(content: [.text(jsonString(status))])
    }
    
    #if canImport(UIKit)
    private func applicationStateString(_ state: UIApplication.State) -> String {
        switch state {
        case .active: return "active"
        case .inactive: return "inactive"
        case .background: return "background"
        default: return "unknown"
        }
    }
    
    private func sceneActivationStateString(_ state: UIScene.ActivationState) -> String {
        switch state {
        case .foregroundActive: return "foregroundActive"
        case .foregroundInactive: return "foregroundInactive"
        case .background: return "background"
        case .unattached: return "unattached"
        default: return "unknown"
        }
    }
    
    private func interfaceOrientationString(_ orientation: UIInterfaceOrientation) -> String {
        switch orientation {
        case .portrait: return "portrait"
        case .portraitUpsideDown: return "portraitUpsideDown"
        case .landscapeLeft: return "landscapeLeft"
        case .landscapeRight: return "landscapeRight"
        case .unknown: return "unknown"
        default: return "unknown"
        }
    }
    
    private func thermalStateString(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        default: return "unknown"
        }
    }
    #endif
    
    private func jsonString(_ dict: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(dict) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
