// AppMemoryTool.swift
// Get app memory usage

import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Tool: Get app memory usage
public final class AppMemoryTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "app_memory",
            description: "Get the current app memory usage including physical footprint, virtual memory, and memory limit",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        var memoryInfo: [String: MCPValue] = [:]
        
        // Get task info
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        
        let result: kern_return_t = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rawPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rawPtr, &count)
            }
        }
        
        if result == KERN_SUCCESS {
            let physicalFootprint = ByteCountFormatter.string(fromByteCount: Int64(info.phys_footprint), countStyle: .memory)
            let virtualMemory = ByteCountFormatter.string(fromByteCount: Int64(info.virtual_size), countStyle: .memory)
            let residentSize = ByteCountFormatter.string(fromByteCount: Int64(info.resident_size), countStyle: .memory)
            let dirtySize = ByteCountFormatter.string(fromByteCount: Int64(info.dirty_size), countStyle: .memory)
            
            memoryInfo["physical_footprint"] = .string(physicalFootprint)
            memoryInfo["physical_footprint_bytes"] = .int(Int(info.phys_footprint))
            memoryInfo["virtual_size"] = .string(virtualMemory)
            memoryInfo["virtual_size_bytes"] = .int(Int(info.virtual_size))
            memoryInfo["resident_size"] = .string(residentSize)
            memoryInfo["resident_size_bytes"] = .int(Int(info.resident_size))
            memoryInfo["dirty_size"] = .string(dirtySize)
            memoryInfo["dirty_size_bytes"] = .int(Int(info.dirty_size))
            
            // Memory limit (if available)
            if info.limit_bytes_remaining > 0 {
                memoryInfo["limit_bytes_remaining"] = .int(Int(info.limit_bytes_remaining))
            }
            
            // Page counts
            memoryInfo["page_faults"] = .int(Int(info.faults))
            memoryInfo["page_ins"] = .int(Int(info.pageins))
            memoryInfo["page_outs"] = .int(Int(info.pageouts))
            memoryInfo["cow_faults"] = .int(Int(info.copy_on_write_faults))
        } else {
            memoryInfo["error"] = .string("Failed to get memory info: \(result)")
        }
        
        // Process info
        let process = ProcessInfo.processInfo
        memoryInfo["physical_memory"] = .string(ByteCountFormatter.string(fromByteCount: Int64(process.physicalMemory), countStyle: .memory))
        memoryInfo["memory_usage_ratio"] = .double(process.systemMemory)
        
        // Cache memory (if available)
        #if canImport(UIKit)
        if let cacheSize = getCacheMemorySize() {
            memoryInfo["cache_size"] = .string(ByteCountFormatter.string(fromByteCount: Int64(cacheSize), countStyle: .memory))
        }
        #endif
        
        return MCPToolResult(content: [.text(jsonString(memoryInfo))])
    }
    
    #if canImport(UIKit)
    private func getCacheMemorySize() -> UInt64? {
        var stats = vm_statistics_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics_data_t>.size / MemoryLayout<integer_t>.size)
        
        let result: kern_return_t = withUnsafeMutablePointer(to: &stats) { statsPtr in
            statsPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rawPtr in
                host_statistics(mach_host_self(), HOST_VM_INFO, rawPtr, &count)
            }
        }
        
        if result == KERN_SUCCESS {
            return UInt64(stats.internal_page_count) * UInt64(vm_page_size)
        }
        return nil
    }
    #endif
    
    private func jsonString(_ dict: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(dict) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
