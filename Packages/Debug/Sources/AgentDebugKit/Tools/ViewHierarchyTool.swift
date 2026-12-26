// ViewHierarchyTool.swift
// Capture and inspect view hierarchy

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Tool: Capture view hierarchy
public final class ViewHierarchyTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "view_hierarchy",
            description: "Capture the current view hierarchy of the app, including all windows, view controllers, and views with their properties",
            inputSchema: MCPInputSchema(
                properties: [
                    "depth": MCPPropertySchema(type: "integer", description: "Maximum depth to traverse (default: unlimited)"),
                    "includeHidden": MCPPropertySchema(type: "boolean", description: "Include hidden views (default: false)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        #if canImport(UIKit)
        let maxDepth = arguments?["depth"]?.intValue
        let includeHidden = arguments?["includeHidden"]?.boolValue ?? false
        
        var hierarchy: [[String: MCPValue]] = []
        
        // Get all windows from all scenes
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            
            for window in windowScene.windows {
                if !includeHidden && window.isHidden { continue }
                
                let windowInfo = captureView(window, depth: 0, maxDepth: maxDepth, includeHidden: includeHidden)
                hierarchy.append(windowInfo)
            }
        }
        
        // Get view controller stack
        var viewControllerStack: [[String: MCPValue]] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene,
                  let rootVC = windowScene.windows.first?.rootViewController else { continue }
            
            viewControllerStack = captureViewControllerStack(rootVC)
        }
        
        let result: [String: MCPValue] = [
            "windows": .array(hierarchy.map { .dictionary($0) }),
            "viewControllerStack": .array(viewControllerStack.map { .dictionary($0) })
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
        #else
        return MCPToolResult(content: [.text("View hierarchy not available on this platform")], isError: true)
        #endif
    }
    
    #if canImport(UIKit)
    private func captureView(_ view: UIView, depth: Int, maxDepth: Int?, includeHidden: Bool) -> [String: MCPValue] {
        var info: [String: MCPValue] = [
            "type": .string(String(describing: type(of: view))),
            "frame": .string(NSStringFromCGRect(view.frame)),
            "bounds": .string(NSStringFromCGRect(view.bounds)),
            "alpha": .double(Double(view.alpha)),
            "isHidden": .bool(view.isHidden),
            "isUserInteractionEnabled": .bool(view.isUserInteractionEnabled),
            "tag": .int(view.tag)
        ]
        
        if let accessibilityId = view.accessibilityIdentifier {
            info["accessibilityIdentifier"] = .string(accessibilityId)
        }
        
        if !view.subviews.isEmpty {
            let nextDepth = depth + 1
            if maxDepth == nil || nextDepth <= maxDepth! {
                var children: [MCPValue] = []
                for subview in view.subviews {
                    if !includeHidden && subview.isHidden { continue }
                    children.append(.dictionary(captureView(subview, depth: nextDepth, maxDepth: maxDepth, includeHidden: includeHidden)))
                }
                if !children.isEmpty {
                    info["subviews"] = .array(children)
                }
            }
        }
        
        return info
    }
    
    private func captureViewControllerStack(_ vc: UIViewController) -> [[String: MCPValue]] {
        var stack: [[String: MCPValue]] = []
        var current: UIViewController? = vc
        
        while let vc = current {
            var info: [String: MCPValue] = [
                "type": .string(String(describing: type(of: vc))),
                "isPresented": .bool(vc.isPresentedViewController != nil || vc.presentingViewController != nil),
                "isBeingPresented": .bool(vc.isBeingPresented),
                "isBeingDismissed": .bool(vc.isBeingDismissed)
            ]
            
            if let title = vc.title {
                info["title"] = .string(title)
            }
            
            // Check for navigation controller
            if let nav = vc as? UINavigationController {
                info["viewControllers"] = .array(nav.viewControllers.map { .string(String(describing: type(of: $0))) })
            }
            
            // Check for tab bar controller
            if let tab = vc as? UITabBarController {
                info["selectedIndex"] = .int(tab.selectedIndex)
                info["viewControllers"] = .array((tab.viewControllers ?? []).map { .string(String(describing: type(of: $0))) })
            }
            
            stack.append(info)
            
            // Move to presented or child
            if let presented = vc.presentedViewController {
                current = presented
            } else if let nav = vc as? UINavigationController, let top = nav.topViewController, top != vc {
                current = top
            } else if let tab = vc as? UITabBarController, let selected = tab.selectedViewController {
                current = selected
            } else {
                break
            }
        }
        
        return stack
    }
    #endif
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
