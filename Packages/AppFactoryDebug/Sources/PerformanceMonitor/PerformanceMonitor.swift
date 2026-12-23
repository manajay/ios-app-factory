import UIKit

/// Performance metrics
public struct PerformanceMetrics {
    public let fps: Double
    public let memory: Double // in MB
    public let cpu: Double // percentage
    public let timestamp: Date

    public init(fps: Double, memory: Double, cpu: Double, timestamp: Date = Date()) {
        self.fps = fps
        self.memory = memory
        self.cpu = cpu
        self.timestamp = timestamp
    }
}

/// Performance monitor delegate
public protocol PerformanceMonitorDelegate: AnyObject {
    func performanceMonitor(_ monitor: PerformanceMonitor, didUpdate metrics: PerformanceMetrics)
}

/// Performance monitor for tracking FPS, memory, and CPU usage
public final class PerformanceMonitor {

    public static let shared = PerformanceMonitor()

    public weak var delegate: PerformanceMonitorDelegate?

    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private var frameCount: Int = 0
    private var currentFPS: Double = 0

    private var timer: Timer?

    public var isMonitoring: Bool = false

    private init() {}

    /// Start monitoring performance metrics
    public func start() {
        guard !isMonitoring else { return }
        isMonitoring = true

        // Start FPS monitoring
        displayLink = CADisplayLink(target: self, selector: #selector(updateFPS))
        displayLink?.add(to: .main, forMode: .common)

        // Start periodic metrics update
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateMetrics()
        }
    }

    /// Stop monitoring performance metrics
    public func stop() {
        guard isMonitoring else { return }
        isMonitoring = false

        displayLink?.invalidate()
        displayLink = nil

        timer?.invalidate()
        timer = nil
    }

    @objc private func updateFPS() {
        if lastTimestamp == 0 {
            lastTimestamp = displayLink?.timestamp ?? 0
            return
        }

        frameCount += 1

        let delta = (displayLink?.timestamp ?? 0) - lastTimestamp
        if delta >= 1.0 {
            currentFPS = Double(frameCount) / delta
            frameCount = 0
            lastTimestamp = displayLink?.timestamp ?? 0
        }
    }

    private func updateMetrics() {
        let metrics = PerformanceMetrics(
            fps: currentFPS,
            memory: currentMemoryUsage(),
            cpu: currentCPUUsage()
        )

        delegate?.performanceMonitor(self, didUpdate: metrics)
    }

    private func currentMemoryUsage() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { return 0 }

        let memoryUsed = Double(info.phys_footprint) / 1024.0 / 1024.0
        return memoryUsed
    }

    private func currentCPUUsage() -> Double {
        var threadsList: thread_act_array_t?
        var threadsCount = mach_msg_type_number_t(0)

        let result = task_threads(mach_task_self_, &threadsList, &threadsCount)

        guard result == KERN_SUCCESS, let threads = threadsList else { return 0 }

        var totalCPU: Double = 0

        for i in 0..<Int(threadsCount) {
            var threadInfo = thread_basic_info()
            var threadInfoCount = mach_msg_type_number_t(THREAD_INFO_MAX)

            let result = withUnsafeMutablePointer(to: &threadInfo) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(threadInfoCount)) {
                    thread_info(threads[i], thread_flavor_t(THREAD_BASIC_INFO), $0, &threadInfoCount)
                }
            }

            guard result == KERN_SUCCESS else { continue }

            if threadInfo.flags & TH_FLAGS_IDLE == 0 {
                totalCPU += Double(threadInfo.cpu_usage) / Double(TH_USAGE_SCALE) * 100.0
            }
        }

        vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: threadsList)), vm_size_t(Int(threadsCount) * MemoryLayout<thread_t>.size))

        return totalCPU
    }

    /// Get current performance metrics snapshot
    public func getCurrentMetrics() -> PerformanceMetrics {
        return PerformanceMetrics(
            fps: currentFPS,
            memory: currentMemoryUsage(),
            cpu: currentCPUUsage()
        )
    }
}
