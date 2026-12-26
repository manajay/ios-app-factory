// AppInfoResource.swift
// App information resource

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Resource: App information
public final class AppInfoResource: MCPResourceHandler {
    
    public var definition: MCPResource {
        MCPResource(
            uri: "app://info",
            name: "App Info",
            title: "Application Information",
            description: "Basic information about the running app",
            mimeType: "application/json"
        )
    }
    
    public var subscribable: Bool { false }
    
    public init() {}
    
    public func read() -> MCPResourceContent? {
        var info: [String: MCPValue] = [:]
        
        #if canImport(UIKit)
        let bundle = Bundle.main
        
        // App info
        info["bundleIdentifier"] = .string(bundle.bundleIdentifier ?? "unknown")
        info["displayName"] = .string(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "unknown")
        
        if let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            info["version"] = .string(version)
        }
        
        if let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
            info["build"] = .string(build)
        }
        
        // Device info
        let device = UIDevice.current
        info["deviceName"] = .string(device.name)
        info["deviceModel"] = .string(device.model)
        info["systemName"] = .string(device.systemName)
        info["systemVersion"] = .string(device.systemVersion)
        info["identifierForVendor"] = .string(device.identifierForVendor?.uuidString ?? "unknown")
        
        // Screen info
        if let screen = UIScreen.main as UIScreen? {
            info["screenScale"] = .double(Double(screen.scale))
            info["screenBounds"] = .string(NSCoder.string(for: screen.bounds))
            info["screenNativeBounds"] = .string(NSCoder.string(for: screen.nativeBounds))
        }
        #endif
        
        // Process info
        let process = ProcessInfo.processInfo
        info["processName"] = .string(process.processName)
        info["hostName"] = .string(process.hostName)
        
        let version = process.operatingSystemVersion
        info["osVersion"] = .string("\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)")
        
        // Encode
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(info),
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }
        
        return MCPResourceContent(
            uri: definition.uri,
            mimeType: "application/json",
            text: text
        )
    }
}
