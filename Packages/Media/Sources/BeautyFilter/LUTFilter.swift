import Foundation
import CoreImage

/// LUT (Look-Up Table) filter for color grading.
public final class LUTFilter: @unchecked Sendable {

    /// LUT data (cube file contents or raw RGB data).
    public let lutData: Data

    /// LUT size (e.g., 33 for 33x33x33).
    public let size: Int

    /// Intensity (0.0 - 1.0).
    public var intensity: Float

    private let ciContext: CIContext

    public init(lutData: Data, size: Int = 33, intensity: Float = 1.0) {
        self.lutData = lutData
        self.size = size
        self.intensity = intensity

        if let device = MTLCreateSystemDefaultDevice() {
            self.ciContext = CIContext(mtlDevice: device)
        } else {
            self.ciContext = CIContext(options: [.useSoftwareRenderer: false])
        }
    }

    /// Create from a .cube LUT file.
    public static func fromCubeFile(url: URL) throws -> LUTFilter {
        let data = try Data(contentsOf: url)
        return try LUTFilter.fromCubeData(data)
    }

    /// Create from .cube file data.
    public static func fromCubeData(_ data: Data) throws -> LUTFilter {
        guard let content = String(data: data, encoding: .utf8) else {
            throw LUTError.invalidFormat
        }

        var size = 0
        var rgbValues: [Float] = []

        let lines = content.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Skip comments and empty lines
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }

            // Parse SIZE
            if trimmed.hasPrefix("LUT_3D_SIZE") {
                let parts = trimmed.split(separator: " ")
                if parts.count >= 2, let s = Int(parts[1]) {
                    size = s
                }
                continue
            }

            // Skip other metadata
            if trimmed.hasPrefix("TITLE") || trimmed.hasPrefix("DOMAIN") {
                continue
            }

            // Parse RGB values
            let parts = trimmed.split(separator: " ")
            if parts.count >= 3 {
                if let r = Float(parts[0]),
                   let g = Float(parts[1]),
                   let b = Float(parts[2]) {
                    rgbValues.append(r)
                    rgbValues.append(g)
                    rgbValues.append(b)
                }
            }
        }

        guard size > 0 else {
            throw LUTError.missingSize
        }

        let expectedCount = size * size * size * 3
        guard rgbValues.count >= expectedCount else {
            throw LUTError.insufficientData(expected: expectedCount, got: rgbValues.count)
        }

        // Convert to Data
        let lutData = rgbValues.withUnsafeBufferPointer { buffer -> Data in
            Data(buffer: buffer)
        }

        return LUTFilter(lutData: lutData, size: size)
    }

    /// Apply the LUT to a CIImage.
    public func apply(to image: CIImage) -> CIImage? {
        guard intensity > 0 else { return image }

        // Use CIColorCube filter
        guard let filter = CIFilter(name: "CIColorCube") else { return image }

        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(size, forKey: "inputCubeDimension")

        // Convert LUT data to the format expected by CIColorCube
        let cubeData = buildCubeData()
        filter.setValue(cubeData, forKey: "inputCubeData")

        guard let filteredImage = filter.outputImage else { return image }

        // Blend with original based on intensity
        if intensity < 1.0 {
            return blend(original: image, filtered: filteredImage, intensity: intensity)
        }

        return filteredImage
    }

    // MARK: - Private

    private func buildCubeData() -> Data {
        // CIColorCube expects RGBA float data
        let pixelCount = size * size * size
        var rgbaData = [Float]()
        rgbaData.reserveCapacity(pixelCount * 4)

        let rgbFloats = lutData.withUnsafeBytes { buffer -> [Float] in
            Array(buffer.bindMemory(to: Float.self))
        }

        for i in 0..<pixelCount {
            let offset = i * 3
            if offset + 2 < rgbFloats.count {
                rgbaData.append(rgbFloats[offset])      // R
                rgbaData.append(rgbFloats[offset + 1])  // G
                rgbaData.append(rgbFloats[offset + 2])  // B
                rgbaData.append(1.0)                     // A
            } else {
                rgbaData.append(contentsOf: [0, 0, 0, 1])
            }
        }

        return rgbaData.withUnsafeBufferPointer { buffer -> Data in
            Data(buffer: buffer)
        }
    }

    private func blend(original: CIImage, filtered: CIImage, intensity: Float) -> CIImage? {
        guard let filter = CIFilter(name: "CISourceOverCompositing") else { return filtered }

        // Create a semi-transparent overlay
        guard let blendFilter = CIFilter(name: "CIDissolveTransition") else { return filtered }
        blendFilter.setValue(original, forKey: kCIInputImageKey)
        blendFilter.setValue(filtered, forKey: kCIInputTargetImageKey)
        blendFilter.setValue(intensity, forKey: kCIInputTimeKey)

        return blendFilter.outputImage
    }
}

// MARK: - LUTError

/// LUT processing errors.
public enum LUTError: Error, Equatable {
    case invalidFormat
    case missingSize
    case insufficientData(expected: Int, got: Int)
    case fileNotFound
}
