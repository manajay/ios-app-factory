// View3DTool.swift
// 3D visualization tools for view hierarchy with performance optimization

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Performance-optimized 3D view hierarchy manager
public final class View3DManager {
    public static let shared = View3DManager()
    
    #if canImport(UIKit)
    private var viewCache: [Int: WeakViewRef] = [:]
    private var cacheVersion: Int = 0
    #endif
    
    private init() {}
    
    #if canImport(UIKit)
    /// Weak reference to UIView to avoid retain cycles
    private final class WeakViewRef {
        weak var view: UIView?
        let id: Int
        let captureVersion: Int
        
        init(view: UIView, id: Int, version: Int) {
            self.view = view
            self.id = id
            self.captureVersion = version
        }
    }
    
    /// Get view by ID from cache
    public func getView(byID id: Int) -> UIView? {
        return viewCache[id]?.view
    }
    
    /// Register view in cache
    public func registerView(_ view: UIView, id: Int) {
        viewCache[id] = WeakViewRef(view: view, id: id, version: cacheVersion)
    }
    
    /// Clear stale cache entries
    public func cleanupCache() {
        viewCache = viewCache.filter { $0.value.view != nil }
    }
    
    /// Increment cache version
    public func incrementVersion() {
        cacheVersion += 1
    }
    
    /// Get cache stats
    public func getCacheStats() -> [String: MCPValue] {
        cleanupCache()
        return [
            "cacheSize": .int(viewCache.count),
            "version": .int(cacheVersion)
        ]
    }
    #endif
}

/// Tool: Export 3D visualization data for view hierarchy
public final class View3DDataTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_3d_data",
            description: "Export 3D visualization data for the view hierarchy, including z-position, global coordinates, and layer depth for 3D rendering",
            inputSchema: MCPInputSchema(
                properties: [
                    "includeHidden": MCPPropertySchema(type: "boolean", description: "Include hidden views (default: false)"),
                    "maxDepth": MCPPropertySchema(type: "integer", description: "Maximum depth to traverse (default: unlimited)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        let startTime = CFAbsoluteTimeGetCurrent()
        
        let includeHidden = arguments?["includeHidden"]?.boolValue ?? false
        let maxDepth = arguments?["maxDepth"]?.intValue
        
        // Cleanup stale cache entries
        View3DManager.shared.cleanupCache()
        View3DManager.shared.incrementVersion()
        
        var nodes: [[String: MCPValue]] = []
        var nodeIndex = 0
        
        // Capture all windows with 3D data
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            
            for window in windowScene.windows {
                if !includeHidden && window.isHidden { continue }
                
                captureView3D(
                    window,
                    parentID: nil,
                    depth: 0,
                    maxDepth: maxDepth,
                    includeHidden: includeHidden,
                    nodes: &nodes,
                    nodeIndex: &nodeIndex
                )
            }
        }
        
        let endTime = CFAbsoluteTimeGetCurrent()
        let captureDuration = endTime - startTime
        
        let result: [String: MCPValue] = [
            "nodeCount": .int(nodes.count),
            "nodes": .array(nodes.map { .dictionary($0) }),
            "timestamp": .string(ISO8601DateFormatter().string(from: Date())),
            "performance": .dictionary([
                "captureDuration": .double(captureDuration),
                "cacheSize": .int(View3DManager.shared.getCacheStats()["cacheSize"]?.intValue ?? 0)
            ])
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("3D view data not available on this platform")], isError: true)
        #endif
    }
    
    #if canImport(UIKit)
    private func captureView3D(
        _ view: UIView,
        parentID: Int?,
        depth: Int,
        maxDepth: Int?,
        includeHidden: Bool,
        nodes: inout [[String: MCPValue]],
        nodeIndex: inout Int
    ) {
        let currentID = nodeIndex
        nodeIndex += 1
        
        // Register view in cache for fast lookup
        View3DManager.shared.registerView(view, id: currentID)
        
        // Get window coordinates
        let windowFrame = view.superview?.convert(view.frame, to: nil) ?? view.frame
        
        // Build node data
        var node: [String: MCPValue] = [
            "id": .int(currentID),
            "parentID": parentID != nil ? .int(parentID!) : .null,
            "type": .string(String(describing: type(of: view))),
            "depth": .int(depth),
            
            // 3D positioning data
            "frame": .string(NSCoder.string(for: view.frame)),
            "windowFrame": .string(NSCoder.string(for: windowFrame)),
            "bounds": .string(NSCoder.string(for: view.bounds)),
            
            // Z-axis data for 3D visualization
            "zPosition": .double(Double(view.layer.zPosition)),
            "zIndex": .int(depth),  // Hierarchical depth for exploded view
            
            // Visual properties
            "alpha": .double(Double(view.alpha)),
            "isHidden": .bool(view.isHidden),
            "backgroundColor": colorToHex(view.backgroundColor),
            "cornerRadius": .double(Double(view.layer.cornerRadius)),
            
            // Layout info
            "center": .string(NSCoder.string(for: view.center)),
            "transform": transformToArray(view.transform)
        ]
        
        if let accessibilityId = view.accessibilityIdentifier {
            node["accessibilityIdentifier"] = .string(accessibilityId)
        }
        
        nodes.append(node)
        
        // Process children
        let nextDepth = depth + 1
        if maxDepth == nil || nextDepth <= maxDepth! {
            for subview in view.subviews {
                if !includeHidden && subview.isHidden { continue }
                
                captureView3D(
                    subview,
                    parentID: currentID,
                    depth: nextDepth,
                    maxDepth: maxDepth,
                    includeHidden: includeHidden,
                    nodes: &nodes,
                    nodeIndex: &nodeIndex
                )
            }
        }
    }
    
    private func colorToHex(_ color: UIColor?) -> MCPValue {
        guard let color = color else { return .null }
        
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        
        let hex = String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        return .string(hex)
    }
    
    private func transformToArray(_ transform: CGAffineTransform) -> MCPValue {
        let values = [transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty]
        return .array(values.map { .double(Double($0)) })
    }
    #endif
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Tool: Capture snapshot of a specific view by ID
public final class ViewSnapshotTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_snapshot",
            description: "Capture a snapshot (screenshot) of a specific view by its ID from view_3d_data",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "integer", description: "View ID from view_3d_data"),
                    "scale": MCPPropertySchema(type: "number", description: "Image scale factor (default: 1.0)")
                ],
                required: ["id"]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        guard let targetID = arguments?["id"]?.intValue else {
            return MCPToolResult(content: [.text("Missing required parameter: id")], isError: true)
        }
        
        let scale = CGFloat(arguments?["scale"]?.doubleValue ?? 1.0)
        
        // Find the view by ID from cache (O(1) lookup)
        guard let view = View3DManager.shared.getView(byID: targetID) else {
            return MCPToolResult(content: [.text("View not found with ID: \(targetID). Run view_3d_data first to populate cache.")], isError: true)
        }
        
        // Capture snapshot
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds)
        let image = renderer.image { context in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        
        // Convert to base64
        guard let data = image.pngData() else {
            return MCPToolResult(content: [.text("Failed to encode image")], isError: true)
        }
        
        let base64 = data.base64EncodedString()
        
        let result: [String: MCPValue] = [
            "id": .int(targetID),
            "type": .string(String(describing: type(of: view))),
            "width": .int(Int(image.size.width)),
            "height": .int(Int(image.size.height)),
            "format": .string("png"),
            "data": .string(base64)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View snapshot not available on this platform")], isError: true)
        #endif
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Tool: Find views by criteria
public final class ViewFindTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_find",
            description: "Find views by type, accessibility identifier, or other criteria",
            inputSchema: MCPInputSchema(
                properties: [
                    "type": MCPPropertySchema(type: "string", description: "View class name (e.g., 'UIButton', 'UILabel')"),
                    "accessibilityIdentifier": MCPPropertySchema(type: "string", description: "Accessibility identifier"),
                    "text": MCPPropertySchema(type: "string", description: "Text content (for UILabel, UIButton, UITextField)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        let targetType = arguments?["type"]?.stringValue
        let targetAccessibilityID = arguments?["accessibilityIdentifier"]?.stringValue
        let targetText = arguments?["text"]?.stringValue
        
        var matches: [[String: MCPValue]] = []
        var nodeIndex = 0
        
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            
            for window in windowScene.windows {
                findViews(
                    window,
                    nodeIndex: &nodeIndex,
                    type: targetType,
                    accessibilityID: targetAccessibilityID,
                    text: targetText,
                    matches: &matches
                )
            }
        }
        
        let result: [String: MCPValue] = [
            "matchCount": .int(matches.count),
            "matches": .array(matches.map { .dictionary($0) })
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View find not available on this platform")], isError: true)
        #endif
    }
    
    #if canImport(UIKit)
    private func findViews(
        _ view: UIView,
        nodeIndex: inout Int,
        type: String?,
        accessibilityID: String?,
        text: String?,
        matches: inout [[String: MCPValue]]
    ) {
        let currentID = nodeIndex
        nodeIndex += 1
        
        var isMatch = true
        
        // Check type
        if let targetType = type {
            let viewType = String(describing: Swift.type(of: view))
            if viewType != targetType {
                isMatch = false
            }
        }
        
        // Check accessibility identifier
        if let targetID = accessibilityID {
            if view.accessibilityIdentifier != targetID {
                isMatch = false
            }
        }
        
        // Check text content
        if let targetText = text {
            var viewText: String? = nil
            
            if let label = view as? UILabel {
                viewText = label.text
            } else if let button = view as? UIButton {
                viewText = button.title(for: .normal)
            } else if let textField = view as? UITextField {
                viewText = textField.text
            } else if let textView = view as? UITextView {
                viewText = textView.text
            }
            
            if viewText != targetText {
                isMatch = false
            }
        }
        
        if isMatch {
            let windowFrame = view.superview?.convert(view.frame, to: nil) ?? view.frame
            
            let match: [String: MCPValue] = [
                "id": .int(currentID),
                "type": .string(String(describing: Swift.type(of: view))),
                "frame": .string(NSCoder.string(for: view.frame)),
                "windowFrame": .string(NSCoder.string(for: windowFrame)),
                "accessibilityIdentifier": view.accessibilityIdentifier != nil ? .string(view.accessibilityIdentifier!) : .null
            ]
            
            matches.append(match)
        }
        
        // Search children
        for subview in view.subviews {
            findViews(subview, nodeIndex: &nodeIndex, type: type, accessibilityID: accessibilityID, text: text, matches: &matches)
        }
    }
    #endif
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Tool: Highlight a view on screen
public final class ViewHighlightTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_highlight",
            description: "Highlight a view on screen with a colored border for visual identification",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "integer", description: "View ID from view_3d_data"),
                    "color": MCPPropertySchema(type: "string", description: "Highlight color (hex format, default: #FF0000)"),
                    "duration": MCPPropertySchema(type: "number", description: "Highlight duration in seconds (default: 3.0, 0 = permanent)")
                ],
                required: ["id"]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        guard let targetID = arguments?["id"]?.intValue else {
            return MCPToolResult(content: [.text("Missing required parameter: id")], isError: true)
        }
        
        let colorHex = arguments?["color"]?.stringValue ?? "#FF0000"
        let duration = arguments?["duration"]?.doubleValue ?? 3.0
        
        // Find the view from cache (O(1) lookup)
        guard let view = View3DManager.shared.getView(byID: targetID) else {
            return MCPToolResult(content: [.text("View not found with ID: \(targetID). Run view_3d_data first to populate cache.")], isError: true)
        }
        
        // Create highlight overlay
        let overlay = UIView(frame: view.bounds)
        overlay.layer.borderColor = colorFromHex(colorHex).cgColor
        overlay.layer.borderWidth = 3.0
        overlay.backgroundColor = UIColor.clear
        overlay.tag = 999999  // Special tag for highlight overlay
        overlay.isUserInteractionEnabled = false
        
        view.addSubview(overlay)
        
        // Remove after duration
        if duration > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                overlay.removeFromSuperview()
            }
        }
        
        let result: [String: MCPValue] = [
            "id": .int(targetID),
            "type": .string(String(describing: type(of: view))),
            "highlighted": .bool(true),
            "color": .string(colorHex),
            "duration": .double(duration)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View highlight not available on this platform")], isError: true)
        #endif
    }
    
    #if canImport(UIKit)
    private func colorFromHex(_ hex: String) -> UIColor {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)
        
        let r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgb & 0x0000FF) / 255.0
        
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }
    #endif
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
