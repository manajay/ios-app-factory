import CoreVideo
import XCTest
@testable import ColorManagement

final class TonemappingProcessorTests: XCTestCase {
    var processor: TonemappingProcessor!

    override func setUp() {
        super.setUp()
        processor = TonemappingProcessor()
    }

    override func tearDown() {
        processor = nil
        super.tearDown()
    }

    // MARK: - Configuration Tests

    func testDefaultConfiguration() {
        let config = TonemappingProcessor.Configuration.hdr10ToSDR

        XCTAssertEqual(config.sourceMaxLuminance, 1000.0)
        XCTAssertEqual(config.targetMaxLuminance, 100.0)
        XCTAssertEqual(config.kneePoint, 0.7)
        XCTAssertTrue(config.preserveChrominance)
    }

    func testHLGConfiguration() {
        let config = TonemappingProcessor.Configuration.hlgToSDR

        XCTAssertEqual(config.sourceMaxLuminance, 1000.0)
        XCTAssertEqual(config.targetMaxLuminance, 100.0)
        XCTAssertEqual(config.kneePoint, 0.85) // Less aggressive for HLG
        XCTAssertTrue(config.preserveChrominance)
    }

    func testCustomConfiguration() {
        let config = TonemappingProcessor.Configuration(
            sourceMaxLuminance: 4000.0,
            targetMaxLuminance: 200.0,
            kneePoint: 0.5,
            preserveChrominance: false
        )

        XCTAssertEqual(config.sourceMaxLuminance, 4000.0)
        XCTAssertEqual(config.targetMaxLuminance, 200.0)
        XCTAssertEqual(config.kneePoint, 0.5)
        XCTAssertFalse(config.preserveChrominance)
    }

    func testKneePointClamping() {
        // Knee point should be clamped to [0, 1]
        let config1 = TonemappingProcessor.Configuration(kneePoint: -0.5)
        XCTAssertEqual(config1.kneePoint, 0.0)

        let config2 = TonemappingProcessor.Configuration(kneePoint: 1.5)
        XCTAssertEqual(config2.kneePoint, 1.0)

        let config3 = TonemappingProcessor.Configuration(kneePoint: 0.5)
        XCTAssertEqual(config3.kneePoint, 0.5)
    }

    func testUpdateConfiguration() {
        let newConfig = TonemappingProcessor.Configuration(
            sourceMaxLuminance: 2000.0,
            targetMaxLuminance: 150.0,
            kneePoint: 0.6,
            preserveChrominance: false
        )

        processor.updateConfiguration(newConfig)

        XCTAssertEqual(processor.configuration.sourceMaxLuminance, 2000.0)
        XCTAssertEqual(processor.configuration.targetMaxLuminance, 150.0)
        XCTAssertEqual(processor.configuration.kneePoint, 0.6)
        XCTAssertFalse(processor.configuration.preserveChrominance)
    }

    // MARK: - Pixel Buffer Processing Tests

    func testSDRContentPassthrough() throws {
        // Create a test pixel buffer
        guard let inputBuffer = createTestPixelBuffer(width: 4, height: 4) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }

        let sdrDisplay = DisplayCapability.sdr

        // SDR content on SDR display should pass through unchanged
        let result = try processor.process(
            frame: inputBuffer,
            from: .rec709,
            to: sdrDisplay
        )

        // For SDR on SDR, the processor should return the same buffer
        // (or an equivalent one if it creates a copy)
        XCTAssertEqual(CVPixelBufferGetWidth(result), 4)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 4)
    }

    func testHDRContentOnHDRDisplayPassthrough() throws {
        guard let inputBuffer = createTestPixelBuffer(width: 4, height: 4) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }

        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: false,
            maxColorSpace: .hdr10
        )

        // HDR10 content on HDR10 display should pass through
        let result = try processor.process(
            frame: inputBuffer,
            from: .hdr10,
            to: hdrDisplay
        )

        XCTAssertEqual(CVPixelBufferGetWidth(result), 4)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 4)
    }

    func testTonemappingCreatesOutputBuffer() throws {
        guard let inputBuffer = createTestPixelBuffer(width: 8, height: 8) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }

        let sdrDisplay = DisplayCapability.sdr

        // HDR content on SDR display should be tonemapped
        let result = try processor.process(
            frame: inputBuffer,
            from: .hdr10,
            to: sdrDisplay
        )

        // Result should be a valid pixel buffer with same dimensions
        XCTAssertEqual(CVPixelBufferGetWidth(result), 8)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 8)
        XCTAssertEqual(
            CVPixelBufferGetPixelFormatType(result),
            CVPixelBufferGetPixelFormatType(inputBuffer)
        )
    }

    func testBatchProcessing() throws {
        let buffers = (0..<3).compactMap { _ -> CVPixelBuffer? in
            createTestPixelBuffer(width: 4, height: 4)
        }

        XCTAssertEqual(buffers.count, 3)

        let sdrDisplay = DisplayCapability.sdr

        let results = try processor.processBatch(
            frames: buffers,
            from: .hdr10,
            to: sdrDisplay
        )

        XCTAssertEqual(results.count, 3)
        for result in results {
            XCTAssertEqual(CVPixelBufferGetWidth(result), 4)
            XCTAssertEqual(CVPixelBufferGetHeight(result), 4)
        }
    }

    // MARK: - Metal Initialization Tests

    func testProcessorWithMetalDisabled() {
        let processorNoMetal = TonemappingProcessor(useMetal: false)
        XCTAssertNotNil(processorNoMetal)
    }

    func testProcessorWithMetalEnabled() {
        let processorWithMetal = TonemappingProcessor(useMetal: true)
        XCTAssertNotNil(processorWithMetal)
    }

    // MARK: - Helper Methods

    private func createTestPixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]

        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        // Fill with test pattern
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let ptr = baseAddress.bindMemory(to: UInt8.self, capacity: bytesPerRow * height)

        // Fill with gradient pattern
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * 4
                ptr[offset + 0] = UInt8(x * 255 / width) // B
                ptr[offset + 1] = UInt8(y * 255 / height) // G
                ptr[offset + 2] = UInt8((x + y) * 255 / (width + height)) // R
                ptr[offset + 3] = 255 // A
            }
        }

        return buffer
    }
}
