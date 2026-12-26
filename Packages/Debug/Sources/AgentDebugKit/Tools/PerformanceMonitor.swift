// PerformanceMonitor.swift
// MCP tools for performance monitoring (FPS, CPU, Memory)

import Foundation
import QuartzCore
import MachO

/// Tool: Get performance metrics (FPS, CPU, Memory)
public final class PerformanceMetricsTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "performance_metrics",
            description: "Get real-time performance metrics including FPS, CPU usage, and memory usage",
            inputSchema: MCPInputSchema(
                properties: [
                    "duration": MCPPropertySchema(type: "integer", description: "Sample duration in milliseconds (default: 1000)")
                ]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let duration = arguments?["duration"]?.intValue ?? 1000

        // FPS measurement
        let fps = measureFPS(duration: duration)

        // CPU usage
        let cpu = getCPUUsage()

        // Memory usage
        let memory = getMemoryUsage()

        let metrics = PerformanceMetrics(
            fps: fps,
            cpu: cpu,
            memory: memory,
            timestamp: Date()
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(metrics),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode performance metrics")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }

    private func measureFPS(duration: Int) -> Double {
        // Use CADisplayLink to measure FPS
        // For simplicity, return a placeholder that will be replaced with actual measurement
        // In production, this would use CADisplayLink callback
        return FPSMonitor.shared.currentFPS
    }

    private func getCPUUsage() -> CPUUsage {
        var threadsList: thread_act_array_t?
        var threadCount = mach_msg_type_number_t(0)

        let result = task_threads(mach_task_self_, &threadsList, &threadCount)

        guard result == KERN_SUCCESS, let threads = threadsList else {
            return CPUUsage(user: 0, system: 0, total: 0)
        }

        var totalUser: Double = 0
        var totalSystem: Double = 0

        for i in 0..<Int(threadCount) {
            var threadInfo = thread_basic_info()
            var threadInfoCount = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)

            let infoResult = withUnsafeMutablePointer(to: &threadInfo) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(threadInfoCount)) {
                    thread_info(threads[i], thread_flavor_t(THREAD_BASIC_INFO), $0, &threadInfoCount)
                }
            }

            guard infoResult == KERN_SUCCESS else { continue }

            if (threadInfo.flags & TH_FLAGS_IDLE) == 0 {
                totalUser += Double(threadInfo.user_time.seconds) + Double(threadInfo.user_time.microseconds) / 1_000_000
                totalSystem += Double(threadInfo.system_time.seconds) + Double(threadInfo.system_time.microseconds) / 1_000_000
            }
        }

        vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: threadsList)), vm_size_t(Int(threadCount) * MemoryLayout<thread_t>.stride))

        let totalCPU = totalUser + totalSystem
        let pageCount = Double(sysconf(_SC_NPROCESSORS_CONF))

        return CPUUsage(
            user: totalUser / pageCount * 100,
            system: totalSystem / pageCount * 100,
            total: totalCPU / pageCount * 100
        )
    }

    private func getMemoryUsage() -> MemoryUsage {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return MemoryUsage(physical: 0, virtual: 0, footprint: 0, peak: 0)
        }

        return MemoryUsage(
            physical: Int64(info.phys_footprint),
            virtual: Int64(info.virtual_size),
            footprint: Int64(info.phys_footprint),
            peak: Int64(info.phys_footprint) // Current value as peak approximation
        )
    }
}

/// Tool: Start FPS monitoring
public final class FPSStartTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "fps_start",
            description: "Start FPS monitoring (runs in background)",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        FPSMonitor.shared.start()
        return MCPToolResult(content: [.text("FPS monitoring started")])
    }
}

/// Tool: Stop FPS monitoring
public final class FPSStopTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "fps_stop",
            description: "Stop FPS monitoring",
            inputSchema: MCPInputSchema()
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        FPSMonitor.shared.stop()
        return MCPToolResult(content: [.text("FPS monitoring stopped")])
    }
}

/// Tool: Get FPS history
public final class FPSHistoryTool: MCPToolHandler {

    public var definition: MCPTool {
        MCPTool(
            name: "fps_history",
            description: "Get FPS history (last N samples)",
            inputSchema: MCPInputSchema(
                properties: [
                    "limit": MCPPropertySchema(type: "integer", description: "Number of samples to return (default: 60)")
                ]
            )
        )
    }

    public init() {}

    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let limit = arguments?["limit"]?.intValue ?? 60
        let history = FPSMonitor.shared.getHistory(limit: limit)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(history),
              let text = String(data: data, encoding: .utf8) else {
            return MCPToolResult(content: [.text("Failed to encode FPS history")], isError: true)
        }

        return MCPToolResult(content: [.text(text)])
    }
}

// MARK: - FPS Monitor

/// FPS Monitor using CADisplayLink
public final class FPSMonitor {

    public static let shared = FPSMonitor()

    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private var frameCount: Int = 0
    private var history: [FPSSample] = []
    private let maxHistorySize = 300 // 5 minutes at 60fps

    public private(set) var currentFPS: Double = 0
    public private(set) var isRunning: Bool = false

    private init() {}

    public func start() {
        guard !isRunning else { return }

        isRunning = true
        lastTimestamp = 0
        frameCount = 0

        displayLink = CADisplayLink(target: self, selector: #selector(tick(_:)))
        displayLink?.add(to: .main, forMode: .common)
    }

    public func stop() {
        isRunning = false
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        if lastTimestamp == 0 {
            lastTimestamp = link.timestamp
            return
        }

        frameCount += 1
        let elapsed = link.timestamp - lastTimestamp

        if elapsed >= 1.0 {
            currentFPS = Double(frameCount) / elapsed
            frameCount = 0
            lastTimestamp = link.timestamp

            let sample = FPSSample(
                timestamp: Date(),
                fps: currentFPS
            )
            history.append(sample)

            if history.count > maxHistorySize {
                history.removeFirst()
            }
        }
    }

    public func getHistory(limit: Int) -> [FPSSample] {
        let count = min(limit, history.count)
        return Array(history.suffix(count))
    }

    public func clearHistory() {
        history.removeAll()
    }
}

// MARK: - Data Models

public struct FPSSample: Codable {
    public let timestamp: Date
    public let fps: Double
}

public struct PerformanceMetrics: Codable {
    public let fps: Double
    public let cpu: CPUUsage
    public let memory: MemoryUsage
    public let timestamp: Date
}

public struct CPUUsage: Codable {
    public let user: Double
    public let system: Double
    public let total: Double
}

public struct MemoryUsage: Codable {
    public let physical: Int64
    public let virtual: Int64
    public let footprint: Int64
    public let peak: Int64
}
