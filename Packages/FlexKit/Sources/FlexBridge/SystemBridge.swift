import Foundation
import JavaScriptCore
import FlexRuntime

#if canImport(UIKit)
import UIKit
#endif

/// Log levels for the System bridge.
public enum LogLevel: String, Sendable {
    case debug
    case info
    case warn
    case error
}

/// Bridge API for system operations.
///
/// Provides JavaScript-callable methods for logging, sleeping, and device info.
///
/// TypeScript interface:
/// ```typescript
/// interface SystemAPI {
///   log(message: string, level?: 'debug' | 'info' | 'warn' | 'error'): void;
///   sleep(ms: number): Promise<void>;
///   getDeviceInfo(): DeviceInfo;
/// }
/// ```
public final class SystemBridge: @unchecked Sendable {
    /// Log handler for custom log processing.
    public var logHandler: ((String, LogLevel) -> Void)?

    /// Creates a new SystemBridge.
    public init() {}

    /// Logs a message with the specified level.
    ///
    /// - Parameters:
    ///   - message: The message to log.
    ///   - level: The log level. Defaults to `.info`.
    public func log(message: String, level: LogLevel = .info) {
        let prefix: String
        switch level {
        case .debug: prefix = "[DEBUG]"
        case .info: prefix = "[INFO]"
        case .warn: prefix = "[WARN]"
        case .error: prefix = "[ERROR]"
        }

        let formattedMessage = "\(prefix) \(message)"
        print(formattedMessage)

        // Call custom handler if set
        logHandler?(message, level)
    }

    /// Sleeps for the specified number of milliseconds.
    ///
    /// - Parameter ms: The number of milliseconds to sleep.
    public func sleep(ms: Int) async {
        let nanoseconds = UInt64(ms) * 1_000_000
        try? await Task.sleep(nanoseconds: nanoseconds)
    }

    /// Returns information about the current device.
    ///
    /// - Returns: A dictionary containing device information.
    public func getDeviceInfo() -> [String: Any] {
        #if canImport(UIKit) && !targetEnvironment(macCatalyst)
        let device = UIDevice.current
        return [
            "name": device.name,
            "systemName": device.systemName,
            "systemVersion": device.systemVersion,
            "model": device.model,
            "identifierForVendor": device.identifierForVendor?.uuidString ?? "unknown",
            "isPad": device.userInterfaceIdiom == .pad,
            "isPhone": device.userInterfaceIdiom == .phone,
            "batteryLevel": device.batteryLevel,
            "batteryState": device.batteryState.rawValue,
            "orientation": device.orientation.rawValue
        ]
        #else
        return [
            "systemName": "macOS",
            "systemVersion": ProcessInfo.processInfo.operatingSystemVersionString,
            "model": "Mac",
            "isPad": false,
            "isPhone": false
        ]
        #endif
    }

    /// Returns the current timestamp in milliseconds.
    ///
    /// - Returns: The current timestamp.
    public func currentTimeMillis() -> Int64 {
        return Int64(Date().timeIntervalSince1970 * 1000)
    }

    /// Registers the System bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        // FlexKit.System.log(message, level)
        runtime.register(at: "FlexKit.System.log") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let message = args[0] as? String ?? ""
            let levelStr = args.count > 1 ? args[1] as? String : nil
            let level = LogLevel(rawValue: levelStr ?? "info") ?? .info
            self.log(message: message, level: level)
            return nil
        }

        // FlexKit.System.sleep(ms)
        runtime.register(at: "FlexKit.System.sleep") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let ms = args[0] as? Int ?? 0

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    await self.sleep(ms: ms)
                    resolve(nil)
                }
            }
        }

        // FlexKit.System.getDeviceInfo()
        runtime.register(at: "FlexKit.System.getDeviceInfo") { [weak self] args in
            guard let self = self else { return nil }
            return self.getDeviceInfo()
        }

        // FlexKit.System.currentTimeMillis()
        runtime.register(at: "FlexKit.System.currentTimeMillis") { [weak self] args in
            guard let self = self else { return nil }
            return self.currentTimeMillis()
        }
    }

    // MARK: - Private

    private func createPromise(
        in context: JSContext,
        executor: @escaping (@escaping (Any?) -> Void, @escaping (String) -> Void) -> Void
    ) -> JSValue {
        let promiseConstructor = context.objectForKeyedSubscript("Promise")
        let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
            executor(
                { value in
                    if let value = value {
                        _ = resolve.call(withArguments: [JSValue.from(value, in: context)])
                    } else {
                        _ = resolve.call(withArguments: [JSValue(nullIn: context)])
                    }
                },
                { error in
                    _ = reject.call(withArguments: [JSValue(object: error, in: context)])
                }
            )
        }
        return promiseConstructor?.construct(withArguments: [executorBlock]) ?? JSValue(nullIn: context)
    }
}
