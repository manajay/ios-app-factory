import Foundation
import CoreImage
import Metal

/// Main beauty filter processor.
///
/// Usage:
/// ```swift
/// let processor = BeautyFilterProcessor()
///
/// // Apply a single filter
/// let result = processor.apply(.smoothing, intensity: 0.5, to: ciImage)
///
/// // Apply multiple filters
/// let params = [
///     FilterParameters(type: .brightness, intensity: 0.2),
///     FilterParameters(type: .smoothing, intensity: 0.5),
/// ]
/// let result = processor.apply(params, to: ciImage)
/// ```
public final class BeautyFilterProcessor: @unchecked Sendable {

    private let ciContext: CIContext
    private let bridge: CIFilterBridge
    private var lutFilter: LUTFilter?

    public init() {
        if let device = MTLCreateSystemDefaultDevice() {
            self.ciContext = CIContext(mtlDevice: device)
        } else {
            self.ciContext = CIContext(options: [.useSoftwareRenderer: false])
        }
        self.bridge = CIFilterBridge()
    }

    /// Set a custom LUT filter.
    public func setLUT(_ lut: LUTFilter?) {
        self.lutFilter = lut
    }

    /// Load a LUT from a .cube file.
    public func loadLUT(from url: URL) throws {
        lutFilter = try LUTFilter.fromCubeFile(url: url)
    }

    // MARK: - Single Filter

    /// Apply a single filter to an image.
    public func apply(_ type: BeautyFilterType, intensity: Float, to image: CIImage) -> CIImage? {
        let params = FilterParameters(type: type, intensity: intensity)
        return apply(params, to: image)
    }

    /// Apply filter parameters to an image.
    public func apply(_ params: FilterParameters, to image: CIImage) -> CIImage? {
        let intensity = params.clampedIntensity

        switch params.type {
        case .brightness:
            return bridge.applyBrightness(to: image, intensity: intensity * 0.5 - 0.25)
        case .contrast:
            return bridge.applyContrast(to: image, intensity: intensity)
        case .saturation:
            return bridge.applySaturation(to: image, intensity: intensity)
        case .exposure:
            return bridge.applyExposure(to: image, intensity: intensity * 2 - 1)
        case .temperature:
            return bridge.applyTemperature(to: image, intensity: intensity)
        case .tint:
            return image // Tint requires custom Metal shader
        case .smoothing:
            return bridge.applySmoothing(to: image, intensity: intensity)
        case .whitening:
            // Whitening = brightness + slight smoothing
            var result = image
            if let bright = bridge.applyBrightness(to: result, intensity: intensity * 0.2) {
                result = bright
            }
            if let smooth = bridge.applySmoothing(to: result, intensity: intensity * 0.3) {
                result = smooth
            }
            return result
        case .sharpening:
            return bridge.applySharpening(to: image, intensity: intensity)
        case .blush:
            return image // Blush requires face detection + custom shader
        case .vintage:
            return bridge.applyVintage(to: image, intensity: intensity)
        case .mono:
            return bridge.applyMono(to: image)
        case .sepia:
            return bridge.applySepia(to: image, intensity: intensity)
        case .fade:
            return bridge.applyFade(to: image, intensity: intensity)
        case .instant:
            return bridge.applyInstant(to: image, intensity: intensity)
        case .process:
            return bridge.applyProcess(to: image, intensity: intensity)
        case .transfer:
            return bridge.applyTransfer(to: image, intensity: intensity)
        case .noir:
            return bridge.applyNoir(to: image)
        case .lut:
            return lutFilter?.apply(to: image)
        }
    }

    // MARK: - Multiple Filters

    /// Apply multiple filters in sequence.
    public func apply(_ params: [FilterParameters], to image: CIImage) -> CIImage? {
        var result = image
        for param in params {
            if let filtered = apply(param, to: result) {
                result = filtered
            }
        }
        return result
    }

    // MARK: - Rendering

    /// Render CIImage to CGImage.
    public func render(_ ciImage: CIImage) -> CGImage? {
        return ciContext.createCGImage(ciImage, from: ciImage.extent)
    }

    /// Render CIImage to JPEG Data.
    public func renderToJPEG(_ ciImage: CIImage, quality: CGFloat = 0.9) -> Data? {
        guard let cgImage = render(ciImage) else { return nil }
        #if canImport(UIKit)
        let uiImage = UIImage(cgImage: cgImage)
        return uiImage.jpegData(compressionQuality: quality)
        #else
        return nil
        #endif
    }

    /// Render CIImage to PNG Data.
    public func renderToPNG(_ ciImage: CIImage) -> Data? {
        guard let cgImage = render(ciImage) else { return nil }
        #if canImport(UIKit)
        let uiImage = UIImage(cgImage: cgImage)
        return uiImage.pngData()
        #else
        return nil
        #endif
    }

    // MARK: - Presets

    /// Apply a preset (commonly used filter combinations).
    public func applyPreset(_ preset: FilterPreset, to image: CIImage) -> CIImage? {
        return apply(preset.parameters, to: image)
    }
}

// MARK: - FilterPreset

/// Common filter presets.
public enum FilterPreset: String, CaseIterable, Sendable {
    case natural
    case portrait
    case vivid
    case warm
    case cool
    case dramatic
    case clean

    public var displayName: String {
        switch self {
        case .natural: return "Natural"
        case .portrait: return "Portrait"
        case .vivid: return "Vivid"
        case .warm: return "Warm"
        case .cool: return "Cool"
        case .dramatic: return "Dramatic"
        case .clean: return "Clean"
        }
    }

    public var parameters: [FilterParameters] {
        switch self {
        case .natural:
            return [
                FilterParameters(type: .saturation, intensity: 1.1),
                FilterParameters(type: .contrast, intensity: 0.05),
                FilterParameters(type: .smoothing, intensity: 0.2),
            ]
        case .portrait:
            return [
                FilterParameters(type: .smoothing, intensity: 0.5),
                FilterParameters(type: .whitening, intensity: 0.3),
                FilterParameters(type: .saturation, intensity: 0.9),
                FilterParameters(type: .sharpening, intensity: 0.3),
            ]
        case .vivid:
            return [
                FilterParameters(type: .saturation, intensity: 1.5),
                FilterParameters(type: .contrast, intensity: 0.2),
                FilterParameters(type: .sharpening, intensity: 0.3),
            ]
        case .warm:
            return [
                FilterParameters(type: .temperature, intensity: 0.3),
                FilterParameters(type: .saturation, intensity: 1.1),
            ]
        case .cool:
            return [
                FilterParameters(type: .temperature, intensity: -0.3),
                FilterParameters(type: .saturation, intensity: 0.9),
            ]
        case .dramatic:
            return [
                FilterParameters(type: .contrast, intensity: 0.4),
                FilterParameters(type: .saturation, intensity: 0.7),
                FilterParameters(type: .sharpening, intensity: 0.5),
            ]
        case .clean:
            return [
                FilterParameters(type: .brightness, intensity: 0.1),
                FilterParameters(type: .contrast, intensity: 0.05),
                FilterParameters(type: .smoothing, intensity: 0.3),
            ]
        }
    }
}

#if canImport(UIKit)
import UIKit
#endif
