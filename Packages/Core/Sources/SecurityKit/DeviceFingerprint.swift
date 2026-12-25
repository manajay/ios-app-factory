import Foundation
import CryptoKit
#if canImport(UIKit)
import UIKit
#endif

/// Generates a device fingerprint from multiple hardware and software attributes.
///
/// Inspired by Chinese banking apps:
/// - Combines multiple device attributes into a unique identifier
/// - Used for device binding and fraud detection
/// - Persistent across app reinstalls (based on hardware)
///
/// Note: This is NOT as reliable as Apple's identifierForVendor.
/// Use it as a supplementary signal for fraud detection, not the primary device identifier.
public struct DeviceFingerprint {

    // MARK: - Types

    /// Components used to build the fingerprint.
    public struct Components: Equatable {
        public let vendorID: String
        public let model: String
        public let systemVersion: String
        public let screenScale: String
        public let screenSize: String
        public let cpuCount: String
        public let physicalMemory: String
        public let timezone: String
        public let locale: String

        /// Combined fingerprint hash (SHA-256 of all components).
        public var hash: String {
            let combined = [
                vendorID, model, systemVersion, screenScale,
                screenSize, cpuCount, physicalMemory, timezone, locale
            ].joined(separator: "|")
            return Data(SHA256.hash(data: Data(combined.utf8))).hexString
        }
    }

    // MARK: - Generation

    /// Generate the current device fingerprint components.
    public static func generate() -> Components {
        Components(
            vendorID: vendorIdentifier,
            model: deviceModel,
            systemVersion: systemVersionString,
            screenScale: screenScaleString,
            screenSize: screenSizeString,
            cpuCount: cpuCountString,
            physicalMemory: physicalMemoryString,
            timezone: TimeZone.current.identifier,
            locale: Locale.current.identifier
        )
    }

    /// Generate just the fingerprint hash string.
    public static func hash() -> String {
        generate().hash
    }

    // MARK: - Component Accessors

    private static var vendorIdentifier: String {
        #if canImport(UIKit)
        return UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        #else
        return "macos-simulator"
        #endif
    }

    private static var deviceModel: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
    }

    private static var systemVersionString: String {
        #if canImport(UIKit)
        return UIDevice.current.systemVersion
        #else
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
        #endif
    }

    private static var screenScaleString: String {
        #if canImport(UIKit)
        return String(UIScreen.main.scale)
        #else
        return "2.0"
        #endif
    }

    private static var screenSizeString: String {
        #if canImport(UIKit)
        let screen = UIScreen.main
        return "\(Int(screen.bounds.width))x\(Int(screen.bounds.height))"
        #else
        return "0x0"
        #endif
    }

    private static var cpuCountString: String {
        String(ProcessInfo.processInfo.activeProcessorCount)
    }

    private static var physicalMemoryString: String {
        String(ProcessInfo.processInfo.physicalMemory)
    }

    // MARK: - Comparison

    /// Check if two fingerprints are from the same device.
    ///
    /// Compares stable hardware attributes, ignoring volatile ones
    /// (timezone, locale, system version).
    public static func isSameDevice(_ a: Components, _ b: Components) -> Bool {
        a.vendorID == b.vendorID &&
        a.model == b.model &&
        a.screenScale == b.screenScale &&
        a.screenSize == b.screenSize &&
        a.cpuCount == b.cpuCount &&
        a.physicalMemory == b.physicalMemory
    }
}
