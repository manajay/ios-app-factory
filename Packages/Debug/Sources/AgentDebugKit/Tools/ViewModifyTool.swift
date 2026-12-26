// ViewModifyTool.swift
// Tools for modifying view properties at runtime

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Tool: Modify view properties (hidden, alpha, frame, backgroundColor, etc.)
public final class ViewModifyTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_modify",
            description: "Modify view properties at runtime. Supports: hidden, alpha, frame, backgroundColor, cornerRadius, border, transform",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "integer", description: "View ID from view_3d_data"),
                    "hidden": MCPPropertySchema(type: "boolean", description: "Set view hidden state"),
                    "alpha": MCPPropertySchema(type: "number", description: "Set view alpha (0.0 - 1.0)"),
                    "frame": MCPPropertySchema(type: "string", description: "Set view frame (format: '{{x, y}, {width, height}}')"),
                    "backgroundColor": MCPPropertySchema(type: "string", description: "Set background color (hex format: #RRGGBB)"),
                    "cornerRadius": MCPPropertySchema(type: "number", description: "Set corner radius"),
                    "borderWidth": MCPPropertySchema(type: "number", description: "Set border width"),
                    "borderColor": MCPPropertySchema(type: "string", description: "Set border color (hex format: #RRGGBB)"),
                    "scale": MCPPropertySchema(type: "number", description: "Set scale transform (uniform)"),
                    "rotation": MCPPropertySchema(type: "number", description: "Set rotation angle in degrees")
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
        
        // Find the view from cache (O(1) lookup)
        guard let view = View3DManager.shared.getView(byID: targetID) else {
            return MCPToolResult(content: [.text("View not found with ID: \(targetID). Run view_3d_data first to populate cache.")], isError: true)
        }
        
        var changes: [String: MCPValue] = [:]
        
        // Apply changes on main thread
        DispatchQueue.main.async {
            // Hidden state
            if let hidden = arguments?["hidden"]?.boolValue {
                view.isHidden = hidden
                changes["hidden"] = .bool(hidden)
            }
            
            // Alpha
            if let alpha = arguments?["alpha"]?.doubleValue {
                view.alpha = CGFloat(alpha)
                changes["alpha"] = .double(alpha)
            }
            
            // Frame
            if let frameStr = arguments?["frame"]?.stringValue {
                let frame = NSCoder.cgRect(for: frameStr)
                if !frame.equalTo(.zero) {
                    view.frame = frame
                    changes["frame"] = .string(frameStr)
                }
            }
            
            // Background color
            if let colorHex = arguments?["backgroundColor"]?.stringValue {
                view.backgroundColor = self.colorFromHex(colorHex)
                changes["backgroundColor"] = .string(colorHex)
            }
            
            // Corner radius
            if let radius = arguments?["cornerRadius"]?.doubleValue {
                view.layer.cornerRadius = CGFloat(radius)
                view.layer.masksToBounds = radius > 0
                changes["cornerRadius"] = .double(radius)
            }
            
            // Border width
            if let width = arguments?["borderWidth"]?.doubleValue {
                view.layer.borderWidth = CGFloat(width)
                changes["borderWidth"] = .double(width)
            }
            
            // Border color
            if let colorHex = arguments?["borderColor"]?.stringValue {
                view.layer.borderColor = self.colorFromHex(colorHex).cgColor
                changes["borderColor"] = .string(colorHex)
            }
            
            // Transform - scale
            if let scale = arguments?["scale"]?.doubleValue {
                view.transform = CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))
                changes["scale"] = .double(scale)
            }
            
            // Transform - rotation
            if let rotation = arguments?["rotation"]?.doubleValue {
                let radians = CGFloat(rotation) * .pi / 180.0
                view.transform = view.transform.rotated(by: radians)
                changes["rotation"] = .double(rotation)
            }
        }
        
        let result: [String: MCPValue] = [
            "id": .int(targetID),
            "type": .string(String(describing: type(of: view))),
            "changes": .dictionary(changes),
            "success": .bool(true)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View modification not available on this platform")], isError: true)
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

/// Tool: Reset view to original state
public final class ViewResetTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_reset",
            description: "Reset view to its original state (before modifications)",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "integer", description: "View ID from view_3d_data")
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
        
        // Find the view from cache
        guard let view = View3DManager.shared.getView(byID: targetID) else {
            return MCPToolResult(content: [.text("View not found with ID: \(targetID)")], isError: true)
        }
        
        // Reset to default values
        DispatchQueue.main.async {
            view.isHidden = false
            view.alpha = 1.0
            view.backgroundColor = nil
            view.layer.cornerRadius = 0
            view.layer.borderWidth = 0
            view.layer.borderColor = nil
            view.transform = .identity
        }
        
        let result: [String: MCPValue] = [
            "id": .int(targetID),
            "type": .string(String(describing: type(of: view))),
            "reset": .bool(true)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View reset not available on this platform")], isError: true)
        #endif
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// Tool: Animate view changes
public final class ViewAnimateTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_animate",
            description: "Animate view property changes with duration and easing",
            inputSchema: MCPInputSchema(
                properties: [
                    "id": MCPPropertySchema(type: "integer", description: "View ID from view_3d_data"),
                    "alpha": MCPPropertySchema(type: "number", description: "Target alpha"),
                    "frame": MCPPropertySchema(type: "string", description: "Target frame"),
                    "scale": MCPPropertySchema(type: "number", description: "Target scale"),
                    "rotation": MCPPropertySchema(type: "number", description: "Target rotation in degrees"),
                    "duration": MCPPropertySchema(type: "number", description: "Animation duration in seconds (default: 0.3)"),
                    "delay": MCPPropertySchema(type: "number", description: "Animation delay in seconds (default: 0)"),
                    "curve": MCPPropertySchema(type: "string", description: "Animation curve: easeInOut, easeIn, easeOut, linear (default: easeInOut)")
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
        
        // Find the view from cache
        guard let view = View3DManager.shared.getView(byID: targetID) else {
            return MCPToolResult(content: [.text("View not found with ID: \(targetID)")], isError: true)
        }
        
        let duration = arguments?["duration"]?.doubleValue ?? 0.3
        let delay = arguments?["delay"]?.doubleValue ?? 0.0
        let curveStr = arguments?["curve"]?.stringValue ?? "easeInOut"
        
        let curve: UIView.AnimationOptions
        switch curveStr {
        case "easeIn": curve = .curveEaseIn
        case "easeOut": curve = .curveEaseOut
        case "linear": curve = .curveLinear
        default: curve = .curveEaseInOut
        }
        
        DispatchQueue.main.async {
            UIView.animate(
                withDuration: duration,
                delay: delay,
                options: curve,
                animations: {
                    if let alpha = arguments?["alpha"]?.doubleValue {
                        view.alpha = CGFloat(alpha)
                    }
                    
                    if let frameStr = arguments?["frame"]?.stringValue {
                        let frame = NSCoder.cgRect(for: frameStr)
                        if !frame.equalTo(.zero) {
                            view.frame = frame
                        }
                    }
                    
                    if let scale = arguments?["scale"]?.doubleValue {
                        view.transform = CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))
                    }
                    
                    if let rotation = arguments?["rotation"]?.doubleValue {
                        let radians = CGFloat(rotation) * .pi / 180.0
                        view.transform = view.transform.rotated(by: radians)
                    }
                },
                completion: nil
            )
        }
        
        let result: [String: MCPValue] = [
            "id": .int(targetID),
            "type": .string(String(describing: type(of: view))),
            "animating": .bool(true),
            "duration": .double(duration),
            "delay": .double(delay),
            "curve": .string(curveStr)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View animation not available on this platform")], isError: true)
        #endif
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
