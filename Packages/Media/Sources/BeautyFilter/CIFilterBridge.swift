import Foundation
import CoreImage
import Metal

/// Bridge between custom filters and Core Image.
public final class CIFilterBridge: @unchecked Sendable {

    private let context: CIContext
    private static let sharedContext: CIContext = {
        if let device = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: device)
        }
        return CIContext(options: [.useSoftwareRenderer: false])
    }()

    public init() {
        self.context = Self.sharedContext
    }

    // MARK: - Basic Adjustments

    /// Apply brightness adjustment.
    public func applyBrightness(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIColorControls") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity, forKey: kCIInputBrightnessKey)
        return filter.outputImage
    }

    /// Apply contrast adjustment.
    public func applyContrast(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIColorControls") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        // Contrast: 0.0 = no contrast, 1.0 = normal, 2.0 = double
        let contrast = 1.0 + intensity
        filter.setValue(contrast, forKey: kCIInputContrastKey)
        return filter.outputImage
    }

    /// Apply saturation adjustment.
    public func applySaturation(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIColorControls") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity, forKey: kCIInputSaturationKey)
        return filter.outputImage
    }

    /// Apply exposure adjustment.
    public func applyExposure(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIExposureAdjust") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity, forKey: kCIInputEVKey)
        return filter.outputImage
    }

    /// Apply temperature adjustment.
    public func applyTemperature(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CITemperatureAndTint") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        // Neutral: 6500K is neutral, lower is warmer, higher is cooler
        let neutral = CIVector(x: CGFloat(6500 - intensity * 2000), y: 0)
        filter.setValue(neutral, forKey: "inputNeutral")
        return filter.outputImage
    }

    // MARK: - Beauty Effects

    /// Apply skin smoothing (blur effect).
    public func applySmoothing(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIGaussianBlur") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity * 10, forKey: kCIInputRadiusKey)
        return filter.outputImage
    }

    /// Apply sharpening.
    public func applySharpening(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CISharpenLuminance") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity, forKey: kCIInputSharpnessKey)
        return filter.outputImage
    }

    // MARK: - Color Effects

    /// Apply sepia tone.
    public func applySepia(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CISepiaTone") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(intensity, forKey: kCIInputIntensityKey)
        return filter.outputImage
    }

    /// Apply vintage effect.
    public func applyVintage(to image: CIImage, intensity: Float) -> CIImage? {
        // Vintage = sepia + reduced contrast + reduced saturation
        var result = image
        if let sepia = applySepia(to: result, intensity: intensity * 0.5) {
            result = sepia
        }
        if let contrast = applyContrast(to: result, intensity: -0.2 * intensity) {
            result = contrast
        }
        if let saturation = applySaturation(to: result, intensity: 1.0 - 0.3 * intensity) {
            result = saturation
        }
        return result
    }

    /// Apply mono (black and white).
    public func applyMono(to image: CIImage) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectMono") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    /// Apply noir effect.
    public func applyNoir(to image: CIImage) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectNoir") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    /// Apply fade effect.
    public func applyFade(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectFade") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    /// Apply instant effect.
    public func applyInstant(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectInstant") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    /// Apply process effect.
    public func applyProcess(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectProcess") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    /// Apply transfer effect.
    public func applyTransfer(to image: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CIPhotoEffectTransfer") else { return image }
        filter.setValue(image, forKey: kCIInputImageKey)
        return filter.outputImage
    }

    // MARK: - Rendering

    /// Render CIImage to CGImage.
    public func render(_ ciImage: CIImage) -> CGImage? {
        return context.createCGImage(ciImage, from: ciImage.extent)
    }

    /// Render CIImage to Data (JPEG).
    public func renderToJPEG(_ ciImage: CIImage, quality: CGFloat = 0.9) -> Data? {
        guard let cgImage = render(ciImage) else { return nil }
        let uiImage = UIImage(cgImage: cgImage)
        return uiImage.jpegData(compressionQuality: quality)
    }

    /// Render CIImage to Data (PNG).
    public func renderToPNG(_ ciImage: CIImage) -> Data? {
        guard let cgImage = render(ciImage) else { return nil }
        let uiImage = UIImage(cgImage: cgImage)
        return uiImage.pngData()
    }
}

#if canImport(UIKit)
import UIKit
#else
// Stub for non-UIKit platforms
public struct UIImage {
    public let cgImage: CGImage
    public init(cgImage: CGImage) {
        self.cgImage = cgImage
    }
    public func jpegData(compressionQuality: CGFloat) -> Data? { nil }
    public func pngData() -> Data? { nil }
}
#endif
