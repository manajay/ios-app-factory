import AVFoundation
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Video color space standards.
///
/// Each case represents a color space / transfer function combination that
/// affects how pixel values map to displayed luminance.
public enum ColorSpace: String, Sendable, Equatable, Codable {
    /// ITU-R BT.709 — standard HDTV color space (SDR).
    /// Most common for broadcast and streaming content.
    case rec709

    /// ITU-R BT.2020 color primaries with SDR transfer function.
    /// Wide color gamut content without HDR luminance range.
    case rec2020SDR

    /// SMPTE ST 2084 (PQ) transfer function with BT.2020 primaries.
    /// Static metadata HDR10 format.
    case hdr10

    /// Hybrid Log-Gamma — ARIB/BBC HDR format.
    /// Backward compatible with SDR displays.
    case hlg

    /// Dolby Vision — proprietary HDR format with dynamic metadata.
    /// Profile 5 lacks HDR10 fallback (shows purple/green on unsupported players).
    case dolbyVision
}

/// Display capability for HDR content rendering.
public struct DisplayCapability: Sendable, Equatable {
    /// Maximum EDR (Extended Dynamic Range) headroom ratio.
    /// 1.0 = SDR display, >1.0 = HDR capable.
    /// e.g., 4.0 means peak brightness is 4x SDR reference white.
    public let edrHeadroom: Double

    /// Whether the display supports HDR10 (SMPTE ST 2084).
    public let supportsHDR10: Bool

    /// Whether the display supports HLG.
    public let supportsHLG: Bool

    /// Whether the display supports Dolby Vision.
    public let supportsDolbyVision: Bool

    /// The maximum color space the display can natively handle.
    public let maxColorSpace: ColorSpace

    public init(
        edrHeadroom: Double = 1.0,
        supportsHDR10: Bool = false,
        supportsHLG: Bool = false,
        supportsDolbyVision: Bool = false,
        maxColorSpace: ColorSpace = .rec709
    ) {
        self.edrHeadroom = edrHeadroom
        self.supportsHDR10 = supportsHDR10
        self.supportsHLG = supportsHLG
        self.supportsDolbyVision = supportsDolbyVision
        self.maxColorSpace = maxColorSpace
    }

    /// A standard SDR display with no HDR capabilities.
    public static let sdr = DisplayCapability(
        edrHeadroom: 1.0,
        supportsHDR10: false,
        supportsHLG: false,
        supportsDolbyVision: false,
        maxColorSpace: .rec709
    )
}

/// Strategy for handling HDR content based on display capabilities.
public enum HDRStrategy: String, Sendable, Equatable, Codable {
    /// Automatically detect display capability and choose the best strategy.
    case auto

    /// Pass HDR content directly to an HDR-capable display.
    /// Only valid when the display supports the content's HDR format.
    case passthrough

    /// Apply tonemapping to convert HDR to SDR.
    /// Preserves highlight details while fitting into SDR luminance range.
    case tonemap

    /// Force convert to Rec.709 color space.
    /// Loses HDR luminance range but ensures compatibility.
    case convert
}

/// Protocol for detecting and managing video color spaces.
///
/// Implementations inspect AVAsset tracks to determine the color space
/// and recommend appropriate rendering strategies.
public protocol ColorSpaceManaging: Sendable {
    /// Detect the color space of a video asset.
    ///
    /// Examines the video track's format descriptions to determine
    /// the color primaries, transfer function, and YCbCr matrix.
    ///
    /// - Parameter asset: The video asset to analyze.
    /// - Returns: The detected color space, defaulting to `.rec709` if unknown.
    func detectColorSpace(from asset: AVAsset) async -> ColorSpace

    /// Detect the current display's HDR capabilities.
    ///
    /// On iOS 16+, queries `UIScreen.potentialEDRHeadroom` and
    /// `CAEDRMetadata` to determine supported HDR formats.
    ///
    /// - Returns: The display's capability profile.
    func detectDisplayCapability() -> DisplayCapability

    /// Determine the appropriate HDR strategy for given content and display.
    ///
    /// - Parameters:
    ///   - colorSpace: The video's color space.
    ///   - display: The display's capabilities.
    ///   - preferredStrategy: The user's preferred strategy (if `.auto`, decides automatically).
    /// - Returns: The resolved strategy to apply.
    func resolveStrategy(
        for colorSpace: ColorSpace,
        display: DisplayCapability,
        preferred: HDRStrategy
    ) -> HDRStrategy
}

/// Default implementation of `ColorSpaceManaging`.
///
/// Uses AVFoundation APIs to inspect video track format descriptions
/// and UIKit/CoreAnimation APIs to query display capabilities.
public final class ColorSpaceManager: ColorSpaceManaging, @unchecked Sendable {
    public init() {}

    public func detectColorSpace(from asset: AVAsset) async -> ColorSpace {
        guard let videoTrack = try? await asset.loadTracks(withMediaType: .video).first else {
            return .rec709
        }

        guard let formatDescriptions = try? await videoTrack.load(.formatDescriptions),
              let formatDescription = formatDescriptions.first
        else {
            return .rec709
        }

        return detectColorSpace(from: formatDescription)
    }

    /// Detect color space from a CMFormatDescription.
    ///
    /// Examines the extension atoms for color information:
    /// - `colr` atom: contains color primaries, transfer function, matrix
    /// - Mastering display content light level metadata (HDR10)
    /// - Dolby Vision configuration record
    public func detectColorSpace(from formatDescription: CMFormatDescription) -> ColorSpace {
        // Check for Dolby Vision first (it has its own configuration atom)
        if hasDolbyVisionMarker(formatDescription) {
            return .dolbyVision
        }

        // Extract color properties from the format description
        let colorPrimaries = getColorPrimaries(formatDescription)
        let transferFunction = getTransferFunction(formatDescription)

        // Determine color space based on primaries and transfer function
        // Using string comparison for portability across SDK versions
        let primariesString = colorPrimaries as String
        let transferString = transferFunction as String

        let isBT2020 = primariesString == (kCVImageBufferColorPrimaries_ITU_R_2020 as String)
        let isBT709 = primariesString == (kCVImageBufferColorPrimaries_ITU_R_709_2 as String)

        // SMPTE 2084 (PQ) and HLG transfer functions
        // Using string literals for portability - these are the actual string values
        // of the constants on iOS/macOS
        let isSMPTE2084 = transferString == "SMPTE 2084"
        let isHLG = transferString == "ITU-R 2100 HLG"

        if isBT2020 && isSMPTE2084 {
            return .hdr10
        } else if isBT2020 && isHLG {
            return .hlg
        } else if isBT2020 {
            return .rec2020SDR
        } else if isBT709 {
            return .rec709
        } else {
            return .rec709
        }
    }

    public func detectDisplayCapability() -> DisplayCapability {
        #if canImport(UIKit) && !targetEnvironment(simulator)
        return detectDisplayCapabilityUIKit()
        #else
        return .sdr
        #endif
    }

    public func resolveStrategy(
        for colorSpace: ColorSpace,
        display: DisplayCapability,
        preferred: HDRStrategy
    ) -> HDRStrategy {
        // SDR content always passes through
        if colorSpace == .rec709 {
            return .passthrough
        }

        // Handle explicit user preference
        switch preferred {
        case .passthrough:
            return .passthrough
        case .tonemap:
            return .tonemap
        case .convert:
            return .convert
        case .auto:
            break
        }

        // Auto mode: decide based on display capability
        switch colorSpace {
        case .rec709:
            return .passthrough

        case .rec2020SDR:
            // Wide gamut SDR: passthrough if display supports BT.2020
            if display.maxColorSpace == .rec2020SDR ||
                display.maxColorSpace == .hdr10 ||
                display.maxColorSpace == .hlg ||
                display.maxColorSpace == .dolbyVision {
                return .passthrough
            }
            return .convert

        case .hdr10:
            if display.supportsHDR10 || display.edrHeadroom > 1.0 {
                return .passthrough
            }
            return .tonemap

        case .hlg:
            if display.supportsHLG || display.edrHeadroom > 1.0 {
                return .passthrough
            }
            return .tonemap

        case .dolbyVision:
            if display.supportsDolbyVision {
                return .passthrough
            }
            // Dolby Vision without support: tonemap if possible
            return .tonemap
        }
    }

    // MARK: - Private helpers

    private func hasDolbyVisionMarker(_ formatDescription: CMFormatDescription) -> Bool {
        // Dolby Vision uses codec type 'dvh1' or 'dvhe'
        let codecType = CMFormatDescriptionGetMediaSubType(formatDescription)
        let codecString = String(format: "%c%c%c%c",
                                 (codecType >> 24) & 0xFF,
                                 (codecType >> 16) & 0xFF,
                                 (codecType >> 8) & 0xFF,
                                 codecType & 0xFF)
        return codecString == "dvh1" || codecString == "dvhe"
    }

    private func getColorPrimaries(_ formatDescription: CMFormatDescription) -> CFString {
        // Try to get color info from extensions
        if let extensions = CMFormatDescriptionGetExtensions(formatDescription) as? [String: Any] {
            // Check for CVImageBuffer color primaries key
            if let primaries = extensions[kCVImageBufferColorPrimariesKey as String] as? String {
                return primaries as CFString
            }
        }

        // Fallback: try to get from video color info
        if let colorInfo = CMFormatDescriptionGetExtensions(formatDescription) as? [String: Any] {
            if let primaries = colorInfo[kCVImageBufferColorPrimariesKey as String] {
                if let cfString = primaries as? String {
                    return cfString as CFString
                }
            }
        }

        return kCVImageBufferColorPrimaries_ITU_R_709_2
    }

    private func getTransferFunction(_ formatDescription: CMFormatDescription) -> CFString {
        if let extensions = CMFormatDescriptionGetExtensions(formatDescription) as? [String: Any] {
            if let transfer = extensions[kCVImageBufferTransferFunctionKey as String] as? String {
                return transfer as CFString
            }
        }

        if let colorInfo = CMFormatDescriptionGetExtensions(formatDescription) as? [String: Any] {
            if let transfer = colorInfo[kCVImageBufferTransferFunctionKey as String] {
                if let cfString = transfer as? String {
                    return cfString as CFString
                }
            }
        }

        return kCVImageBufferTransferFunction_ITU_R_709_2
    }

    #if canImport(UIKit) && !targetEnvironment(simulator)
    private func detectDisplayCapabilityUIKit() -> DisplayCapability {
        guard let screen = UIScreen.main as? UIScreen else {
            return .sdr
        }

        var edrHeadroom: Double = 1.0
        var supportsHDR10 = false
        var supportsHLG = false
        var supportsDolbyVision = false
        var maxColorSpace: ColorSpace = .rec709

        // iOS 16+ provides EDR headroom
        if #available(iOS 16.0, *) {
            edrHeadroom = Double(screen.potentialEDRHeadroom)
        }

        // Check for HDR support via CAEDRMetadata availability
        // This is a simplified check; real implementation would query
        // the display's actual capabilities via IOKit or private APIs
        if edrHeadroom > 1.0 {
            supportsHDR10 = true
            supportsHLG = true
            maxColorSpace = .hdr10
        }

        // Dolby Vision detection requires checking display capabilities
        // which is not publicly available; assume not supported unless
        // the device is known to support it (e.g., iPhone 15 Pro with
        // ProDisplay XDR)

        return DisplayCapability(
            edrHeadroom: edrHeadroom,
            supportsHDR10: supportsHDR10,
            supportsHLG: supportsHLG,
            supportsDolbyVision: supportsDolbyVision,
            maxColorSpace: maxColorSpace
        )
    }
    #endif
}
