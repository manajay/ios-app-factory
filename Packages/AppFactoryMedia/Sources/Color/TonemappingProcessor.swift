import CoreVideo
import Foundation
#if canImport(Metal)
import Metal
#endif

/// Processes HDR frames and converts them to SDR using tonemapping.
///
/// The tonemapping processor applies the ITU-R BT.2390 EOTF curve to
/// compress HDR luminance values into the SDR range while preserving
/// highlight details and maintaining perceptual brightness.
///
/// ## Implementation Notes
///
/// This implementation provides a CPU-based tonemapping algorithm suitable
/// for development and testing. For production use with high-resolution
/// content, a Metal shader implementation is recommended for better
/// performance.
///
/// ## Tonemapping Algorithm
///
/// Uses a modified Reinhard tonemapping operator with BT.2390-inspired
/// knee point calculation:
///
/// ```
/// output = input / (input + knee_point)
/// ```
///
/// Where `knee_point` is derived from the content's maximum luminance
/// and the display's peak brightness capability.
public final class TonemappingProcessor: @unchecked Sendable {
    /// Configuration for tonemapping parameters.
    public struct Configuration: Sendable {
        /// Maximum luminance of the source content in nits (cd/m²).
        /// HDR10 static metadata typically specifies this value.
        /// Default: 1000 nits (typical HDR10 master).
        public let sourceMaxLuminance: Float

        /// Maximum luminance of the target display in nits.
        /// For SDR displays, this is typically 100-300 nits.
        /// Default: 100 nits (SDR reference white).
        public let targetMaxLuminance: Float

        /// Knee point for the tonemapping curve.
        /// Controls where the curve starts compressing highlights.
        /// Range: 0.0 to 1.0, where 1.0 = no compression.
        /// Default: 0.7 (aggressive compression for HDR→SDR).
        public let kneePoint: Float

        /// Whether to preserve chrominance during tonemapping.
        /// When true, only luminance is compressed; color saturation
        /// is maintained. When false, full color space conversion occurs.
        /// Default: true.
        public let preserveChrominance: Bool

        public init(
            sourceMaxLuminance: Float = 1000.0,
            targetMaxLuminance: Float = 100.0,
            kneePoint: Float = 0.7,
            preserveChrominance: Bool = true
        ) {
            self.sourceMaxLuminance = sourceMaxLuminance
            self.targetMaxLuminance = targetMaxLuminance
            self.kneePoint = min(max(kneePoint, 0.0), 1.0)
            self.preserveChrominance = preserveChrominance
        }

        /// Default configuration for HDR10 to SDR conversion.
        public static let hdr10ToSDR = Configuration(
            sourceMaxLuminance: 1000.0,
            targetMaxLuminance: 100.0,
            kneePoint: 0.7,
            preserveChrominance: true
        )

        /// Configuration for HLG to SDR conversion.
        /// HLG is backward compatible, so less aggressive compression.
        public static let hlgToSDR = Configuration(
            sourceMaxLuminance: 1000.0,
            targetMaxLuminance: 100.0,
            kneePoint: 0.85,
            preserveChrominance: true
        )
    }

    /// The current configuration.
    public private(set) var configuration: Configuration

    #if canImport(Metal)
    /// Optional Metal device for GPU-accelerated processing.
    private let device: MTLDevice?

    /// Metal command queue for GPU operations.
    private let commandQueue: MTLCommandQueue?
    #endif

    /// Creates a tonemapping processor with the specified configuration.
    ///
    /// - Parameters:
    ///   - configuration: Tonemapping parameters. Defaults to HDR10→SDR.
    ///   - useMetal: Whether to attempt Metal acceleration. Defaults to true.
    public init(
        configuration: Configuration = .hdr10ToSDR,
        useMetal: Bool = true
    ) {
        self.configuration = configuration

        #if canImport(Metal)
        if useMetal {
            self.device = MTLCreateSystemDefaultDevice()
            self.commandQueue = device?.makeCommandQueue()
        } else {
            self.device = nil
            self.commandQueue = nil
        }
        #else
        _ = useMetal
        #endif
    }

    /// Updates the tonemapping configuration.
    ///
    /// - Parameter configuration: New configuration to apply.
    public func updateConfiguration(_ configuration: Configuration) {
        self.configuration = configuration
    }

    /// Process a single frame and apply tonemapping.
    ///
    /// Converts an HDR frame to SDR by compressing luminance values
    /// while preserving color information.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The input frame in HDR color space.
    ///   - sourceColorSpace: The source color space (e.g., .hdr10, .hlg).
    ///   - targetCapability: The target display capability.
    /// - Returns: A new pixel buffer with tonemapped content, or the original
    ///   if no processing is needed (e.g., SDR content on SDR display).
    /// - Throws: `TonemappingError` if processing fails.
    public func process(
        frame pixelBuffer: CVPixelBuffer,
        from sourceColorSpace: ColorSpace,
        to targetCapability: DisplayCapability
    ) throws -> CVPixelBuffer {
        // SDR content on SDR display: no processing needed
        if sourceColorSpace == .rec709 && targetCapability.edrHeadroom <= 1.0 {
            return pixelBuffer
        }

        // HDR content on HDR display: passthrough
        if targetCapability.edrHeadroom > 1.0 {
            switch sourceColorSpace {
            case .hdr10 where targetCapability.supportsHDR10:
                return pixelBuffer
            case .hlg where targetCapability.supportsHLG:
                return pixelBuffer
            case .dolbyVision where targetCapability.supportsDolbyVision:
                return pixelBuffer
            default:
                break
            }
        }

        // Apply tonemapping
        #if canImport(Metal)
        if device != nil, commandQueue != nil {
            return try processWithMetal(pixelBuffer)
        }
        #endif

        return try processWithCPU(pixelBuffer)
    }

    /// Batch process multiple frames.
    ///
    /// - Parameters:
    ///   - frames: Array of input pixel buffers.
    ///   - sourceColorSpace: The source color space.
    ///   - targetCapability: The target display capability.
    /// - Returns: Array of tonemapped pixel buffers.
    public func processBatch(
        frames: [CVPixelBuffer],
        from sourceColorSpace: ColorSpace,
        to targetCapability: DisplayCapability
    ) throws -> [CVPixelBuffer] {
        return try frames.map { try process(frame: $0, from: sourceColorSpace, to: targetCapability) }
    }

    // MARK: - CPU Processing

    private func processWithCPU(_ inputBuffer: CVPixelBuffer) throws -> CVPixelBuffer {
        let width = CVPixelBufferGetWidth(inputBuffer)
        let height = CVPixelBufferGetHeight(inputBuffer)
        let pixelFormat = CVPixelBufferGetPixelFormatType(inputBuffer)

        // Create output buffer
        var outputBuffer: CVPixelBuffer?
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            pixelFormat,
            attributes as CFDictionary,
            &outputBuffer
        )

        guard status == kCVReturnSuccess, let output = outputBuffer else {
            throw TonemappingError.bufferCreationFailed(status: Int(status))
        }

        // Lock buffers
        CVPixelBufferLockBaseAddress(inputBuffer, .readOnly)
        CVPixelBufferLockBaseAddress(output, [])

        defer {
            CVPixelBufferUnlockBaseAddress(inputBuffer, .readOnly)
            CVPixelBufferUnlockBaseAddress(output, [])
        }

        guard let inputBaseAddress = CVPixelBufferGetBaseAddress(inputBuffer),
              let outputBaseAddress = CVPixelBufferGetBaseAddress(output)
        else {
            throw TonemappingError.bufferLockFailed
        }

        let inputBytesPerRow = CVPixelBufferGetBytesPerRow(inputBuffer)
        let outputBytesPerRow = CVPixelBufferGetBytesPerRow(output)

        // Process each pixel
        // Note: This is a simplified implementation assuming BGRA format.
        // Production code should handle different pixel formats properly.
        let luminanceScale = configuration.targetMaxLuminance / configuration.sourceMaxLuminance
        let kneePoint = configuration.kneePoint

        for y in 0..<height {
            let inputRowStart = y * inputBytesPerRow
            let outputRowStart = y * outputBytesPerRow

            for x in 0..<width {
                let pixelOffset = x * 4 // Assuming 4 bytes per pixel (BGRA)
                let inputPixel = inputBaseAddress.advanced(by: inputRowStart + pixelOffset)
                    .assumingMemoryBound(to: UInt8.self)
                let outputPixel = outputBaseAddress.advanced(by: outputRowStart + pixelOffset)
                    .assumingMemoryBound(to: UInt8.self)

                // Convert to float [0, 1]
                let r = Float(inputPixel[2]) / 255.0 // BGRA format
                let g = Float(inputPixel[1]) / 255.0
                let b = Float(inputPixel[0]) / 255.0

                // Calculate luminance (BT.709 coefficients)
                let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b

                // Apply tonemapping curve
                let tonemappedLuminance = applyTonemapCurve(
                    luminance: luminance,
                    kneePoint: kneePoint,
                    scale: luminanceScale
                )

                // Scale color channels
                let scale = luminance > 0 ? tonemappedLuminance / luminance : 0
                let outR = min(max(r * scale, 0), 1)
                let outG = min(max(g * scale, 0), 1)
                let outB = min(max(b * scale, 0), 1)

                // Convert back to UInt8
                outputPixel[2] = UInt8(outR * 255) // R
                outputPixel[1] = UInt8(outG * 255) // G
                outputPixel[0] = UInt8(outB * 255) // B
                outputPixel[3] = inputPixel[3] // Alpha unchanged
            }
        }

        return output
    }

    /// Apply the tonemapping curve to a luminance value.
    ///
    /// Uses a modified Reinhard operator with BT.2390-inspired knee point:
    /// ```
    /// output = input / (input + knee_point * (1 - input))
    /// ```
    ///
    /// - Parameters:
    ///   - luminance: Input luminance in [0, 1] range (may exceed 1 for HDR).
    ///   - kneePoint: Where the curve starts compressing.
    ///   - scale: Luminance scale factor (target / source max luminance).
    /// - Returns: Tonemapped luminance in [0, 1] range.
    private func applyTonemapCurve(
        luminance: Float,
        kneePoint: Float,
        scale: Float
    ) -> Float {
        // Scale HDR luminance to target range
        let scaled = luminance * scale

        // Apply modified Reinhard tonemapping
        // This preserves shadows while compressing highlights
        let denominator = scaled + kneePoint * (1.0 - scaled)
        guard denominator > 0 else { return scaled }

        return scaled / denominator
    }

    // MARK: - Metal Processing (Stub)

    #if canImport(Metal)
    private func processWithMetal(_ inputBuffer: CVPixelBuffer) throws -> CVPixelBuffer {
        // Metal shader implementation would go here.
        // For now, fall back to CPU processing.
        //
        // Production implementation would:
        // 1. Create MTLTexture from CVPixelBuffer
        // 2. Execute tonemapping shader
        // 3. Write result to output CVPixelBuffer
        //
        // This provides ~10-100x speedup for 4K content.
        return try processWithCPU(inputBuffer)
    }
    #endif
}

/// Errors that can occur during tonemapping processing.
public enum TonemappingError: Error, Sendable {
    /// Failed to create output pixel buffer.
    case bufferCreationFailed(status: Int)

    /// Failed to lock pixel buffer memory.
    case bufferLockFailed

    /// Invalid input pixel format.
    case invalidPixelFormat

    /// Metal processing failed.
    case metalProcessingFailed(message: String)
}
