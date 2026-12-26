// PermissionGuard.swift
// Permission preflight checks and sandbox protection
// Lightweight design: uses runtime checks to avoid hard framework dependencies

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Permission capability types
public enum MCPCapability: String, Codable, CaseIterable {
    case calendar
    case reminders
    case contacts
    case health
    case location
    case camera
    case photoLibrary
    case microphone
    case notifications
    case bluetooth
    case motion
    case speechRecognition
    case network
    case fileSystem
}

/// Permission status
public enum MCPPermissionStatus: String, Codable {
    case authorized
    case denied
    case notDetermined
    case restricted
    case unknown
}

/// Permission check result
public struct PermissionCheckResult: Codable {
    public let capability: MCPCapability
    public let status: MCPPermissionStatus
    public let message: String?
    
    public init(capability: MCPCapability, status: MCPPermissionStatus, message: String? = nil) {
        self.capability = capability
        self.status = status
        self.message = message
    }
}

/// Permission guard for MCP tools
/// Uses runtime availability checks to avoid hard framework dependencies
public final class PermissionGuard {
    public static let shared = PermissionGuard()
    
    private init() {}
    
    /// Check permission for a capability using runtime checks
    public func checkPermission(_ capability: MCPCapability) -> PermissionCheckResult {
        switch capability {
        case .network:
            return checkNetworkAccess()
        case .fileSystem:
            return checkFileSystemAccess()
        case .camera, .photoLibrary, .location, .contacts,
             .calendar, .reminders, .microphone, .notifications,
             .bluetooth, .motion, .health, .speechRecognition:
            return checkSystemPermission(capability)
        }
    }
    
    /// Check all permissions and return summary
    public func checkAllPermissions() -> [PermissionCheckResult] {
        return MCPCapability.allCases.map { checkPermission($0) }
    }
    
    /// Get permissions required by a specific tool
    public func requiredPermissions(for toolName: String) -> [MCPCapability] {
        switch toolName {
        case "screenshot", "view_snapshot":
            return [.photoLibrary]
        case "network_query", "network_stats", "network_detail":
            return [.network]
        default:
            return []
        }
    }
    
    /// Preflight check: verify all required permissions before tool execution
    public func preflightCheck(toolName: String) -> PermissionCheckResult? {
        let required = requiredPermissions(for: toolName)
        for capability in required {
            let result = checkPermission(capability)
            if result.status == .denied || result.status == .restricted {
                return result
            }
        }
        return nil
    }
    
    // MARK: - Safe permission checks using runtime availability
    
    private func checkSystemPermission(_ capability: MCPCapability) -> PermissionCheckResult {
        #if canImport(UIKit)
        // Use NSClassFromString to check framework availability at runtime
        switch capability {
        case .camera:
            return checkCameraPermission()
        case .photoLibrary:
            return checkPhotoLibraryPermission()
        case .location:
            return checkLocationPermission()
        case .contacts:
            return checkContactsPermission()
        case .calendar:
            return checkCalendarPermission()
        case .reminders:
            return checkRemindersPermission()
        case .microphone:
            return checkMicrophonePermission()
        case .notifications:
            return checkNotificationsPermission()
        case .bluetooth:
            return checkBluetoothPermission()
        case .motion:
            return checkMotionPermission()
        case .health:
            return checkHealthPermission()
        case .speechRecognition:
            return checkSpeechPermission()
        default:
            return PermissionCheckResult(capability: capability, status: .unknown)
        }
        #else
        return PermissionCheckResult(
            capability: capability,
            status: .unknown,
            message: "System permission check not available on this platform"
        )
        #endif
    }
    
    private func checkNetworkAccess() -> PermissionCheckResult {
        // Network is generally available; check if restricted
        return PermissionCheckResult(
            capability: .network,
            status: .authorized,
            message: "Network access available"
        )
    }
    
    private func checkFileSystemAccess() -> PermissionCheckResult {
        let paths = SandboxGuard.shared.getSafePaths()
        if paths.isEmpty {
            return PermissionCheckResult(
                capability: .fileSystem,
                status: .denied,
                message: "No accessible file system paths"
            )
        }
        return PermissionCheckResult(
            capability: .fileSystem,
            status: .authorized,
            message: "Sandbox file system access available"
        )
    }
    
    #if canImport(UIKit)
    private func checkCameraPermission() -> PermissionCheckResult {
        // Check if AVFoundation is available
        guard NSClassFromString("AVCaptureDevice") != nil else {
            return PermissionCheckResult(capability: .camera, status: .unknown, message: "AVFoundation not available")
        }
        return PermissionCheckResult(capability: .camera, status: .notDetermined, message: "Camera permission requires runtime request")
    }
    
    private func checkPhotoLibraryPermission() -> PermissionCheckResult {
        guard NSClassFromString("PHPhotoLibrary") != nil else {
            return PermissionCheckResult(capability: .photoLibrary, status: .unknown, message: "Photos framework not available")
        }
        return PermissionCheckResult(capability: .photoLibrary, status: .notDetermined, message: "Photo library permission requires runtime request")
    }
    
    private func checkLocationPermission() -> PermissionCheckResult {
        guard NSClassFromString("CLLocationManager") != nil else {
            return PermissionCheckResult(capability: .location, status: .unknown, message: "CoreLocation not available")
        }
        return PermissionCheckResult(capability: .location, status: .notDetermined, message: "Location permission requires runtime request")
    }
    
    private func checkContactsPermission() -> PermissionCheckResult {
        guard NSClassFromString("CNContactStore") != nil else {
            return PermissionCheckResult(capability: .contacts, status: .unknown, message: "Contacts framework not available")
        }
        return PermissionCheckResult(capability: .contacts, status: .notDetermined, message: "Contacts permission requires runtime request")
    }
    
    private func checkCalendarPermission() -> PermissionCheckResult {
        guard NSClassFromString("EKEventStore") != nil else {
            return PermissionCheckResult(capability: .calendar, status: .unknown, message: "EventKit not available")
        }
        return PermissionCheckResult(capability: .calendar, status: .notDetermined, message: "Calendar permission requires runtime request")
    }
    
    private func checkRemindersPermission() -> PermissionCheckResult {
        guard NSClassFromString("EKEventStore") != nil else {
            return PermissionCheckResult(capability: .reminders, status: .unknown, message: "EventKit not available")
        }
        return PermissionCheckResult(capability: .reminders, status: .notDetermined, message: "Reminders permission requires runtime request")
    }
    
    private func checkMicrophonePermission() -> PermissionCheckResult {
        guard NSClassFromString("AVAudioSession") != nil else {
            return PermissionCheckResult(capability: .microphone, status: .unknown, message: "AVFoundation not available")
        }
        return PermissionCheckResult(capability: .microphone, status: .notDetermined, message: "Microphone permission requires runtime request")
    }
    
    private func checkNotificationsPermission() -> PermissionCheckResult {
        guard NSClassFromString("UNUserNotificationCenter") != nil else {
            return PermissionCheckResult(capability: .notifications, status: .unknown, message: "UserNotifications not available")
        }
        return PermissionCheckResult(capability: .notifications, status: .notDetermined, message: "Notifications permission requires runtime request")
    }
    
    private func checkBluetoothPermission() -> PermissionCheckResult {
        guard NSClassFromString("CBCentralManager") != nil else {
            return PermissionCheckResult(capability: .bluetooth, status: .unknown, message: "CoreBluetooth not available")
        }
        return PermissionCheckResult(capability: .bluetooth, status: .notDetermined, message: "Bluetooth permission requires runtime request")
    }
    
    private func checkMotionPermission() -> PermissionCheckResult {
        guard NSClassFromString("CMMotionActivityManager") != nil else {
            return PermissionCheckResult(capability: .motion, status: .unknown, message: "CoreMotion not available")
        }
        return PermissionCheckResult(capability: .motion, status: .notDetermined, message: "Motion permission requires runtime request")
    }
    
    private func checkHealthPermission() -> PermissionCheckResult {
        guard NSClassFromString("HKHealthStore") != nil else {
            return PermissionCheckResult(capability: .health, status: .unknown, message: "HealthKit not available")
        }
        return PermissionCheckResult(capability: .health, status: .notDetermined, message: "Health permission requires runtime request")
    }
    
    private func checkSpeechPermission() -> PermissionCheckResult {
        guard NSClassFromString("SFSpeechRecognizer") != nil else {
            return PermissionCheckResult(capability: .speechRecognition, status: .unknown, message: "Speech framework not available")
        }
        return PermissionCheckResult(capability: .speechRecognition, status: .notDetermined, message: "Speech recognition permission requires runtime request")
    }
    #endif
}

/// Sandbox path protection
public final class SandboxGuard {
    public static let shared = SandboxGuard()
    
    private init() {}
    
    /// Check if a path is safe (no path traversal attacks)
    public func isSafePath(_ path: String, allowedRoot: String? = nil) -> Bool {
        // Check for path traversal patterns
        let dangerousPatterns = ["../", "..\\", "/..", "\\.."]
        for pattern in dangerousPatterns {
            if path.contains(pattern) {
                return false
            }
        }
        
        // Check for null bytes
        if path.contains("\0") {
            return false
        }
        
        // If allowedRoot is specified, ensure path is within it
        if let root = allowedRoot {
            let normalizedPath = (path as NSString).standardizingPath
            let normalizedRoot = (root as NSString).standardizingPath
            
            if !normalizedPath.hasPrefix(normalizedRoot) {
                return false
            }
        }
        
        return true
    }
    
    /// Get safe app sandbox paths
    public func getSafePaths() -> [String: String] {
        let fileManager = FileManager.default
        
        var paths: [String: String] = [:]
        
        if let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            paths["documents"] = documentsURL.path
        }
        
        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            paths["caches"] = cachesURL.path
        }
        
        paths["temporary"] = fileManager.temporaryDirectory.path
        paths["bundle"] = Bundle.main.bundlePath
        
        return paths
    }
    
    /// Validate and sanitize a file path
    public func sanitizePath(_ path: String) -> String? {
        guard isSafePath(path) else {
            return nil
        }
        return (path as NSString).standardizingPath
    }
    
    /// Check if a path is within the app sandbox
    public func isWithinSandbox(_ path: String) -> Bool {
        let bundlePath = Bundle.main.bundlePath
        let fileManager = FileManager.default
        
        var sandboxRoots = [bundlePath]
        
        if let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            sandboxRoots.append(documentsURL.path)
        }
        
        if let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            sandboxRoots.append(cachesURL.path)
        }
        
        sandboxRoots.append(fileManager.temporaryDirectory.path)
        
        let normalizedPath = (path as NSString).standardizingPath
        
        for root in sandboxRoots {
            if normalizedPath.hasPrefix(root) {
                return true
            }
        }
        
        return false
    }
}
