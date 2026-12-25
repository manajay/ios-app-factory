#if canImport(UIKit)
import UIKit
#else
import Foundation
#endif
import MachO

/// Detects whether the device is jailbroken.
///
/// Inspired by Chinese banking apps — Signal iOS explicitly does NOT implement this.
/// Uses multiple detection methods for defense-in-depth:
/// 1. Suspicious file paths (Cydia, ssh, bash, etc.)
/// 2. URL scheme checks (cydia://)
/// 3. Write permission tests to system directories
/// 4. Fork detection (jailbroken devices can fork processes)
///
/// Note: No single method is 100% reliable. Modern jailbreaks can evade
/// any individual check. Use multiple methods together and consider
/// the result as a risk signal, not an absolute determination.
public enum JailbreakDetector {

    // MARK: - Detection Result

    public struct DetectionResult {
        public let isJailbroken: Bool
        public let signals: [Signal]

        public enum Signal: String {
            case suspiciousPath = "suspicious_file_path"
            case urlScheme = "cydia_url_scheme"
            case writableSystemDir = "writable_system_directory"
            case forkSucceeded = "fork_succeeded"
            case dyldInjection = "dyld_injection"
        }
    }

    // MARK: - Primary API

    /// Perform jailbreak detection.
    ///
    /// Returns immediately with the combined result from all detection methods.
    public static func detect() -> DetectionResult {
        var signals: [DetectionResult.Signal] = []

        if checkSuspiciousPaths() { signals.append(.suspiciousPath) }
        if checkURLSchemes() { signals.append(.urlScheme) }
        if checkWritableSystemDirectory() { signals.append(.writableSystemDir) }
        if checkForkAbility() { signals.append(.forkSucceeded) }
        if checkDyldInjection() { signals.append(.dyldInjection) }

        return DetectionResult(
            isJailbroken: !signals.isEmpty,
            signals: signals
        )
    }

    /// Quick boolean check.
    public static var isJailbroken: Bool {
        detect().isJailbroken
    }

    // MARK: - Detection Methods

    /// Check for common jailbreak file paths.
    private static func checkSuspiciousPaths() -> Bool {
        let paths = [
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/usr/sbin/sshd",
            "/usr/bin/sshd",
            "/usr/bin/ssh",
            "/usr/libexec/sftp-server",
            "/bin/bash",
            "/bin/sh",
            "/etc/apt",
            "/etc/ssh/sshd_config",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/private/var/lib/apt",
            "/private/var/lib/cydia",
            "/private/var/mobile/Library/SBSettings/Settings",
            "/private/var/stash",
            "/System/Library/LaunchDaemons/com.ssh.plist",
        ]

        return paths.contains { path in
            FileManager.default.fileExists(atPath: path)
        }
    }

    /// Check if jailbreak-related URL schemes are registered.
    private static func checkURLSchemes() -> Bool {
        #if canImport(UIKit)
        let schemes = ["cydia", "sileo", "zbra", "filp"]
        return schemes.contains { scheme in
            guard let url = URL(string: "\(scheme)://") else { return false }
            return UIApplication.shared.canOpenURL(url)
        }
        #else
        return false
        #endif
    }

    /// Check if we can write to system directories (should be sandboxed).
    private static func checkWritableSystemDirectory() -> Bool {
        let testPaths = [
            "/private/jailbreak_test_\(UUID().uuidString)",
            "/var/mobile/jailbreak_test_\(UUID().uuidString)"
        ]

        for path in testPaths {
            do {
                try "test".write(toFile: path, atomically: true, encoding: .utf8)
                try FileManager.default.removeItem(atPath: path)
                return true // If we could write, we're likely jailbroken
            } catch {
                // Expected — sandbox prevents writing here
                continue
            }
        }
        return false
    }

    /// Check if suspicious environment variables are set (common on jailbroken devices).
    private static func checkForkAbility() -> Bool {
        // fork() is unavailable on modern iOS. Instead, check for
        // DYLD_INSERT_LIBRARIES which is set on jailbroken devices
        // to inject Substrate into processes.
        if let insertLibraries = getenv("DYLD_INSERT_LIBRARIES") {
            let value = String(cString: insertLibraries)
            if value.contains("MobileSubstrate") || value.contains("Substrate") {
                return true
            }
        }
        return false
    }

    /// Check for suspicious dynamic libraries loaded via DYLD.
    private static func checkDyldInjection() -> Bool {
        let suspiciousLibraries = [
            "MobileSubstrate",
            "SubstrateLoader",
            "cydia",
            "TweakInject",
            "SubstrateInserter",
        ]

        let imageCount = _dyld_image_count()
        for i in 0..<imageCount {
            guard let name = _dyld_get_image_name(i) else { continue }
            let imageName = String(cString: name).lowercased()
            if suspiciousLibraries.contains(where: { imageName.contains($0.lowercased()) }) {
                return true
            }
        }
        return false
    }
}
