import Foundation
import CoreImage

/// Types of beauty filters available.
public enum BeautyFilterType: String, CaseIterable, Sendable {
    // Basic adjustments
    case brightness
    case contrast
    case saturation
    case exposure
    case temperature
    case tint

    // Beauty effects
    case smoothing
    case whitening
    case sharpening
    case blush

    // Color effects
    case vintage
    case mono
    case sepia
    case fade
    case instant
    case process
    case transfer
    case noir

    // LUT filters
    case lut

    /// Display name for the filter.
    public var displayName: String {
        switch self {
        case .brightness: return "Brightness"
        case .contrast: return "Contrast"
        case .saturation: return "Saturation"
        case .exposure: return "Exposure"
        case .temperature: return "Temperature"
        case .tint: return "Tint"
        case .smoothing: return "Smoothing"
        case .whitening: return "Whitening"
        case .sharpening: return "Sharpening"
        case .blush: return "Blush"
        case .vintage: return "Vintage"
        case .mono: return "Mono"
        case .sepia: return "Sepia"
        case .fade: return "Fade"
        case .instant: return "Instant"
        case .process: return "Process"
        case .transfer: return "Transfer"
        case .noir: return "Noir"
        case .lut: return "Custom LUT"
        }
    }

    /// Category of the filter.
    public var category: FilterCategory {
        switch self {
        case .brightness, .contrast, .saturation, .exposure, .temperature, .tint:
            return .adjustment
        case .smoothing, .whitening, .sharpening, .blush:
            return .beauty
        case .vintage, .mono, .sepia, .fade, .instant, .process, .transfer, .noir:
            return .effect
        case .lut:
            return .lut
        }
    }

    /// Whether the filter has adjustable intensity.
    public var hasIntensity: Bool {
        switch self {
        case .mono, .noir, .lut:
            return false
        default:
            return true
        }
    }

    /// Default intensity value (0.0 - 1.0).
    public var defaultIntensity: Float {
        switch self {
        case .brightness, .contrast, .saturation, .exposure:
            return 0.0
        case .temperature, .tint:
            return 0.0
        case .smoothing:
            return 0.5
        case .whitening:
            return 0.3
        case .sharpening:
            return 0.5
        case .blush:
            return 0.2
        case .vintage, .sepia, .fade, .instant, .process, .transfer:
            return 1.0
        default:
            return 0.0
        }
    }
}

/// Filter categories.
public enum FilterCategory: String, CaseIterable, Sendable {
    case adjustment = "Adjustments"
    case beauty = "Beauty"
    case effect = "Effects"
    case lut = "LUT"
}

/// Filter parameters.
public struct FilterParameters: Sendable, Equatable {
    public var type: BeautyFilterType
    public var intensity: Float
    public var lutData: Data?

    public init(type: BeautyFilterType, intensity: Float = 0.5, lutData: Data? = nil) {
        self.type = type
        self.intensity = intensity
        self.lutData = lutData
    }

    /// Clamped intensity (0.0 - 1.0).
    public var clampedIntensity: Float {
        max(0.0, min(1.0, intensity))
    }
}
