import CoreVideo
import XCTest
#if canImport(Metal)
import Metal
#endif
@testable import ColorManagement

/// Performance benchmarks for tonemapping processors.
///
/// Compares CPU vs Metal GPU performance for HDR to SDR conversion.
/// Tests various resolutions from HD to 4K.
///
/// ## Running Tests
///
/// Performance tests require a Metal-capable device (not simulator).
/// Run with: `swift test --filter MetalTonemappingPerformanceTests`
final class MetalTonemappingPerformanceTests: XCTestCase {
    
    var cpuProcessor: TonemappingProcessor!
    #if canImport(Metal)
    var metalProcessor: MetalTonemappingProcessor?
    #endif
    
    override func setUp() {
        super.setUp()
        // Force CPU-only processor for comparison
        cpuProcessor = TonemappingProcessor(useMetal: false)
        
        #if canImport(Metal)
        do {
            metalProcessor = try MetalTonemappingProcessor()
        } catch {
            metalProcessor = nil
        }
        #endif
    }
    
    override func tearDown() {
        cpuProcessor = nil
        #if canImport(Metal)
        metalProcessor = nil
        #endif
        super.tearDown()
    }
    
    // MARK: - Performance Benchmarks
    
    /// Benchmark: 1080p frame processing (CPU vs Metal)
    func testPerformance1080p() throws {
        let width = 1920
        let height = 1080
        
        guard let testBuffer = createTestPixelBuffer(width: width, height: height) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        let iterations = 10
        
        // CPU performance
        measure(metrics: [XCTClockMetric(), XCTApplicationLaunchMetric()]) {
            for _ in 0..<iterations {
                do {
                    _ = try cpuProcessor.process(
                        frame: testBuffer,
                        from: .hdr10,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("CPU processing failed: \(error)")
                }
            }
        }
        
        #if canImport(Metal)
        guard let metal = metalProcessor else {
            print("Metal not available, skipping Metal benchmark")
            return
        }
        
        // Metal performance
        measure {
            for _ in 0..<iterations {
                do {
                    _ = try metal.process(
                        frame: testBuffer,
                        from: .hdr10,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("Metal processing failed: \(error)")
                }
            }
        }
        #endif
    }
    
    /// Benchmark: 4K frame processing (CPU vs Metal)
    func testPerformance4K() throws {
        let width = 3840
        let height = 2160
        
        guard let testBuffer = createTestPixelBuffer(width: width, height: height) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        let iterations = 5
        
        // CPU performance
        measure {
            for _ in 0..<iterations {
                do {
                    _ = try cpuProcessor.process(
                        frame: testBuffer,
                        from: .hdr10,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("CPU processing failed: \(error)")
                }
            }
        }
        
        #if canImport(Metal)
        guard let metal = metalProcessor else {
            print("Metal not available, skipping Metal benchmark")
            return
        }
        
        // Metal performance - target: < 10ms per frame
        measure {
            for _ in 0..<iterations {
                do {
                    _ = try metal.process(
                        frame: testBuffer,
                        from: .hdr10,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("Metal processing failed: \(error)")
                }
            }
        }
        #endif
    }
    
    /// Benchmark: Batch processing performance
    func testBatchProcessingPerformance() throws {
        let width = 1920
        let height = 1080
        let frameCount = 30  // 1 second at 30fps
        
        let buffers = (0..<frameCount).compactMap { _ -> CVPixelBuffer? in
            createTestPixelBuffer(width: width, height: height)
        }
        
        XCTAssertEqual(buffers.count, frameCount)
        
        let sdrDisplay = DisplayCapability.sdr
        
        // CPU batch performance
        measure {
            do {
                _ = try cpuProcessor.processBatch(
                    frames: buffers,
                    from: .hdr10,
                    to: sdrDisplay
                )
            } catch {
                XCTFail("CPU batch processing failed: \(error)")
            }
        }
        
        #if canImport(Metal)
        guard let metal = metalProcessor else {
            print("Metal not available, skipping Metal benchmark")
            return
        }
        
        // Metal batch performance
        measure {
            do {
                _ = try metal.processBatch(
                    frames: buffers,
                    from: .hdr10,
                    to: sdrDisplay
                )
            } catch {
                XCTFail("Metal batch processing failed: \(error)")
            }
        }
        #endif
    }
    
    /// Benchmark: HLG tonemapping performance
    func testHLGPerformance() throws {
        let width = 1920
        let height = 1080
        
        guard let testBuffer = createTestPixelBuffer(width: width, height: height) else {
            XCTFail("Failed to create test pixel buffer")
            return
        }
        
        let sdrDisplay = DisplayCapability.sdr
        let iterations = 10
        
        // CPU performance
        measure {
            for _ in 0..<iterations {
                do {
                    _ = try cpuProcessor.process(
                        frame: testBuffer,
                        from: .hlg,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("CPU processing failed: \(error)")
                }
            }
        }
        
        #if canImport(Metal)
        guard let metal = metalProcessor else {
            print("Metal not available, skipping Metal benchmark")
            return
        }
        
        // Metal performance
        measure {
            for _ in 0..<iterations {
                do {
                    _ = try metal.process(
                        frame: testBuffer,
                        from: .hlg,
                        to: sdrDisplay
                    )
                } catch {
                    XCTFail("Metal processing failed: \(error)")
                }
            }
        }
        #endif
    }
    
    // MARK: - Memory Usage Tests
    
    /// Test memory usage during batch processing
    func testMemoryUsage() throws {
        let width = 1920
        let height = 1080
        let frameCount = 100
        
        let sdrDisplay = DisplayCapability.sdr
        
        // Process frames in batches to test memory management
        for batch in 0..<5 {
            let buffers = (0..<frameCount).compactMap { _ -> CVPixelBuffer? in
                createTestPixelBuffer(width: width, height: height)
            }
            
            let results = try cpuProcessor.processBatch(
                frames: buffers,
                from: .hdr10,
                to: sdrDisplay
            )
            
            XCTAssertEqual(results.count, frameCount)
            
            // Results should be released after each iteration
            // (ARC handles this, but we verify no leaks by processing multiple batches)
        }
    }
    
    // MARK: - Helper Methods
    
    private func createTestPixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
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
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )
        
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }
        
        // Fill with HDR test pattern (high luminance values)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        
        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }
        
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let ptr = baseAddress.bindMemory(to: UInt8.self, capacity: bytesPerRow * height)
        
        // Fill with gradient pattern simulating HDR content
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * 4
                // Simulate HDR values (brighter than SDR)
                let intensity = UInt8(min(255, (x + y) * 255 / (width + height) + 50))
                ptr[offset + 0] = intensity // B
                ptr[offset + 1] = intensity // G
                ptr[offset + 2] = intensity // R
                ptr[offset + 3] = 255 // A
            }
        }
        
        return buffer
    }
}
