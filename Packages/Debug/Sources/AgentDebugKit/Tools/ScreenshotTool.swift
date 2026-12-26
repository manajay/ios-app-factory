// ScreenshotTool.swift
// Capture app screenshot

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Tool: Capture screenshot
public final class ScreenshotTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "screenshot",
            description: "Capture a screenshot of the current app screen and return it as base64-encoded image data",
            inputSchema: MCPInputSchema(
                properties: [
                    "format": MCPPropertySchema(type: "string", description: "Image format: 'png' or 'jpeg' (default: png)", enumValues: ["png", "jpeg"]),
                    "quality": MCPPropertySchema(type: "number", description: "JPEG quality 0.0-1.0 (default: 0.8)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        let format = arguments?["format"]?.stringValue ?? "png"
        let quality = arguments?["quality"]?.doubleValue ?? 0.8
        
        // Capture screenshot on main thread
        var imageData: Data?
        var mimeType = "image/png"
        
        DispatchQueue.main.sync {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = windowScene.windows.first else {
                return
            }
            
            let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
            let image = renderer.image { context in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            
            switch format.lowercased() {
            case "jpeg", "jpg":
                imageData = image.jpegData(compressionQuality: CGFloat(quality))
                mimeType = "image/jpeg"
            default:
                imageData = image.pngData()
                mimeType = "image/png"
            }
        }
        
        guard let data = imageData else {
            return MCPToolResult(
                content: [.text("Failed to capture screenshot")],
                isError: true
            )
        }
        
        let base64 = data.base64EncodedString()
        
        return MCPToolResult(content: [
            .image(data: base64, mimeType: mimeType),
            .text("Screenshot captured: \(data.count) bytes, format: \(format)")
        ])
        #else
        return MCPToolResult(content: [.text("Screenshot not available on this platform")], isError: true)
        #endif
    }
}
