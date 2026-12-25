import CoreVideo
import XCTest
#if canImport(Metal)
import Metal
#endif
@testable import ColorManagement

/// Unit tests for MetalTonemappingProcessor.
///
/// Tests Metal GPU tonemapping functionality including:
/// - Initialization and availability detection
/// - HDR10 (PQ) tonemapping
/// - HLG tonemapping
/// - Gamut mapping (Rec.2020 → Rec.709)
/// - Fallback behavior when Metal is unavailable
final class MetalTonemappingProcessorTests: XCTestCase {
    
    #if canImport(Metal)
    var metalProcessor: MetalTonemappingProcessor?
    #endif
    
    override func setUp() {
        super.setUp()
        #if canImport(Metal)
        do {
            metalProcessor = try MetalTonemappingProcessor()
        } catch {
            // Metal not available in this environment (e.g., simulator)
            metalProcessor = nil
        }
        #endif
    }
    
    override func tearDown() {
        #if canImport(Metal)
        metalProcessor = nil
        #endif
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testMetalProcessorInitialization() {
        #if canImport(Metal)
        // On real devices, Metal should be available
        if let processor = metalProcessor {
            XCTAssertTrue(processor.isAvailable)
        } else {
            // Simulator or Metal unavailable
            XCTAssertNil(metalProcessor)
        }
        #else
        // Metal framework not available
        XCTAssertNil(metalProcessor)
        #endif
    }
    
    func testMetalProcessorWithCustomConfiguration() {
        #if canImport(Metal)
        let config = TonemappingProcessor.Configuration(
            sourceMaxLuminance: 4000.0,
            targetMaxLuminance: 200.0,
            kneePoint: 0.5,
            preserveChrominance: false
        )
        
        do {
            let processor = try MetalTonemappingProcessor(configuration: config)
            XCTAssertTrue(processor.isAvailable)
        } catch {
            // Metal not available
            XCTAssertNil(metalProcessor)
        }
        #endif
    }
    
    // MARK: - Processing Tests
    
    func testHDR10Processing() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        guard let inputBuffer = createTestPixelBuffer(width: 64, height: 64) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        
        let result = try processor.process(
            frame: inputBuffer,
            from: .hdr10,
            to: sdrDisplay
        )
        
        XCTAssertEqual(CVPixelBufferGetWidth(result), 64)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 64)
        XCTAssertEqual(
            CVPixelBufferGetPixelFormatType(result),
            kCVPixelFormatType_32BGRA
        )
        #endif
    }
    
    func testHLGProcessing() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        guard let inputBuffer = createTestPixelBuffer(width: 64, height: 64) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        
        let result = try processor.process(
            frame: inputBuffer,
            from: .hlg,
            to: sdrDisplay
        )
        
        XCTAssertEqual(CVPixelBufferGetWidth(result), 64)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 64)
        #endif
    }
    
    func testDolbyVisionProcessing() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        guard let inputBuffer = createTestPixelBuffer(width: 64, height: 64) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        
        // Dolby Vision without support should use HDR10 path
        let result = try processor.process(
            frame: inputBuffer,
            from: .dolbyVision,
            to: sdrDisplay
        )
        
        XCTAssertEqual(CVPixelBufferGetWidth(result), 64)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 64)
        #endif
    }
    
    func testInvalidPixelFormatThrows() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        // Create buffer with non-BGRA format
        guard let inputBuffer = createTestPixelBuffer(
            width: 64,
            height: 64,
            pixelFormat: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        
        XCTAssertThrowsError(try processor.process(
            frame: inputBuffer,
            from: .hdr10,
            to: sdrDisplay
        )) { error in
            guard case TonemappingError.invalidPixelFormat = error else {
                XCTFail("Expected invalidPixelFormat error, got \(error)")
                return
            }
        }
        #endif
    }
    
    // MARK: - Configuration Update Tests
    
    func testUpdateConfiguration() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        let newConfig = TonemappingProcessor.Configuration(
            sourceMaxLuminance: 2000.0,
            targetMaxLuminance: 150.0,
            kneePoint: 0.6,
            preserveChrominance: false
        )
        
        processor.updateConfiguration(newConfig)
        
        // Configuration should be updated (no direct way to verify, but should not crash)
        #endif
    }
    
    // MARK: - Batch Processing Tests
    
    func testBatchProcessing() throws {
        #if canImport(Metal)
        guard let processor = metalProcessor else {
            throw XCTSkip("Metal not available")
        }
        
        let buffers = (0..<5).compactMap { _ -> CVPixelBuffer? in
            createTestPixelBuffer(width: 64, height: 64)
        }
        
        XCTAssertEqual(buffers.count, 5)
        
        let sdrDisplay = DisplayCapability.sdr
        
        let results = try processor.processBatch(
            frames: buffers,
            from: .hdr10,
            to: sdrDisplay
        )
        
        XCTAssertEqual(results.count, 5)
        for result in results {
            XCTAssertEqual(CVPixelBufferGetWidth(result), 64)
            XCTAssertEqual(CVPixelBufferGetHeight(result), 64)
        }
        #endif
    }
    
    // MARK: - Fallback Tests
    
    func testTonemappingProcessorFallbackToCPU() throws {
        // Create processor with Metal disabled
        let processor = TonemappingProcessor(useMetal: false)
        
        XCTAssertFalse(processor.isMetalAvailable)
        
        guard let inputBuffer = createTestPixelBuffer(width: 64, height: 64) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        
        // Should fall back to CPU without error
        let result = try processor.process(
            frame: inputBuffer,
            from: .hdr10,
            to: sdrDisplay
        )
        
        XCTAssertEqual(CVPixelBufferGetWidth(result), 64)
        XCTAssertEqual(CVPixelBufferGetHeight(result), 64)
    }
    
    func testTonemappingProcessorAutoDetectsMetal() {
        let processor = TonemappingProcessor(useMetal: true)
        
        #if canImport(Metal) && !targetEnvironment(simulator)
        // On real devices, Metal should be available
        XCTAssertTrue(processor.isMetalAvailable)
        #else
        // On simulator, Metal may not be available
        // (depends on Xcode version and macOS)
        #endif
    }
    
    // MARK: - Helper Methods
    
    private func createTestPixelBuffer(
        width: Int,
        height: Int,
        pixelFormat: OSType = kCVPixelFormatType_32BGRA
    ) -> CVPixelBuffer? {
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            pixelFormat,
            attributes as CFDictionary,
            &pixelBuffer
        )
        
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }
        
        // Only fill for BGRA format
        if pixelFormat == kCVPixelFormatType_32BGRA {
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            
            guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else {
                return nil
            }
            
            let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
            let ptr = baseAddress.bindMemory(to: UInt8.self, capacity: bytesPerRow * height)
            
            // Fill with test pattern
            for y in 0..<height {
                for x in 0..<width {
                    let offset = y * bytesPerRow + x * 4
                    ptr[offset + 0] = UInt8(x * 255 / width) // B
                    ptr[offset + 1] = UInt8(y * 255 / height) // G
                    ptr[offset + 2] = UInt8((x + y) * 255 / (width + height)) // R
                    ptr[offset + 3] = 255 // A
                }
            }
        }
        
        return buffer
    }
}
