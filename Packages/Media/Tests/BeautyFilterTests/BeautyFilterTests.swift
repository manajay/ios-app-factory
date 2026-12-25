import XCTest
@testable import BeautyFilter
import CoreImage

// MARK: - FilterType Tests

final class FilterTypeTests: XCTestCase {

    func testAllCases() {
        XCTAssertTrue(BeautyFilterType.allCases.count > 0)
    }

    func testDisplayNames() {
        for type in BeautyFilterType.allCases {
            XCTAssertFalse(type.displayName.isEmpty, "\(type) should have a display name")
        }
    }

    func testCategories() {
        for type in BeautyFilterType.allCases {
            let validCategories = FilterCategory.allCases.map { $0.rawValue }
            XCTAssertTrue(validCategories.contains(type.category.rawValue))
        }
    }

    func testHasIntensity() {
        XCTAssertFalse(BeautyFilterType.mono.hasIntensity)
        XCTAssertFalse(BeautyFilterType.noir.hasIntensity)
        XCTAssertTrue(BeautyFilterType.brightness.hasIntensity)
        XCTAssertTrue(BeautyFilterType.smoothing.hasIntensity)
    }

    func testDefaultIntensity() {
        XCTAssertEqual(BeautyFilterType.brightness.defaultIntensity, 0.0)
        XCTAssertEqual(BeautyFilterType.smoothing.defaultIntensity, 0.5)
        XCTAssertEqual(BeautyFilterType.vintage.defaultIntensity, 1.0)
    }
}

// MARK: - FilterCategory Tests

final class FilterCategoryTests: XCTestCase {

    func testAllCategories() {
        XCTAssertEqual(FilterCategory.allCases.count, 4)
        XCTAssertTrue(FilterCategory.allCases.contains(.adjustment))
        XCTAssertTrue(FilterCategory.allCases.contains(.beauty))
        XCTAssertTrue(FilterCategory.allCases.contains(.effect))
        XCTAssertTrue(FilterCategory.allCases.contains(.lut))
    }
}

// MARK: - FilterParameters Tests

final class FilterParametersTests: XCTestCase {

    func testCreation() {
        let params = FilterParameters(type: .brightness, intensity: 0.5)
        XCTAssertEqual(params.type, .brightness)
        XCTAssertEqual(params.intensity, 0.5)
        XCTAssertNil(params.lutData)
    }

    func testClampedIntensity() {
        let lowParams = FilterParameters(type: .brightness, intensity: -0.5)
        XCTAssertEqual(lowParams.clampedIntensity, 0.0)

        let highParams = FilterParameters(type: .brightness, intensity: 1.5)
        XCTAssertEqual(highParams.clampedIntensity, 1.0)

        let normalParams = FilterParameters(type: .brightness, intensity: 0.5)
        XCTAssertEqual(normalParams.clampedIntensity, 0.5)
    }

    func testEquality() {
        let params1 = FilterParameters(type: .brightness, intensity: 0.5)
        let params2 = FilterParameters(type: .brightness, intensity: 0.5)
        XCTAssertEqual(params1, params2)
    }
}

// MARK: - FilterPreset Tests

final class FilterPresetTests: XCTestCase {

    func testAllPresets() {
        XCTAssertTrue(FilterPreset.allCases.count > 0)
    }

    func testPresetDisplayNames() {
        for preset in FilterPreset.allCases {
            XCTAssertFalse(preset.displayName.isEmpty)
        }
    }

    func testPresetParameters() {
        for preset in FilterPreset.allCases {
            XCTAssertFalse(preset.parameters.isEmpty, "\(preset) should have parameters")
        }
    }
}

// MARK: - CIFilterBridge Tests

final class CIFilterBridgeTests: XCTestCase {

    var bridge: CIFilterBridge!
    var testImage: CIImage!

    override func setUp() {
        super.setUp()
        bridge = CIFilterBridge()

        // Create a small test image
        let color = CIColor(red: 0.5, green: 0.5, blue: 0.5)
        testImage = CIImage(color: color).cropped(to: CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    func testBrightness() {
        let result = bridge.applyBrightness(to: testImage, intensity: 0.1)
        XCTAssertNotNil(result)
    }

    func testContrast() {
        let result = bridge.applyContrast(to: testImage, intensity: 0.1)
        XCTAssertNotNil(result)
    }

    func testSaturation() {
        let result = bridge.applySaturation(to: testImage, intensity: 1.5)
        XCTAssertNotNil(result)
    }

    func testExposure() {
        let result = bridge.applyExposure(to: testImage, intensity: 0.5)
        XCTAssertNotNil(result)
    }

    func testTemperature() {
        let result = bridge.applyTemperature(to: testImage, intensity: 0.5)
        XCTAssertNotNil(result)
    }

    func testSmoothing() {
        let result = bridge.applySmoothing(to: testImage, intensity: 0.5)
        XCTAssertNotNil(result)
    }

    func testSharpening() {
        let result = bridge.applySharpening(to: testImage, intensity: 0.5)
        XCTAssertNotNil(result)
    }

    func testSepia() {
        let result = bridge.applySepia(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }

    func testVintage() {
        let result = bridge.applyVintage(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }

    func testMono() {
        let result = bridge.applyMono(to: testImage)
        XCTAssertNotNil(result)
    }

    func testNoir() {
        let result = bridge.applyNoir(to: testImage)
        XCTAssertNotNil(result)
    }

    func testFade() {
        let result = bridge.applyFade(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }

    func testInstant() {
        let result = bridge.applyInstant(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }

    func testProcess() {
        let result = bridge.applyProcess(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }

    func testTransfer() {
        let result = bridge.applyTransfer(to: testImage, intensity: 1.0)
        XCTAssertNotNil(result)
    }
}

// MARK: - BeautyFilterProcessor Tests

final class BeautyFilterProcessorTests: XCTestCase {

    var processor: BeautyFilterProcessor!
    var testImage: CIImage!

    override func setUp() {
        super.setUp()
        processor = BeautyFilterProcessor()

        let color = CIColor(red: 0.5, green: 0.5, blue: 0.5)
        testImage = CIImage(color: color).cropped(to: CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    func testApplyBrightness() {
        let result = processor.apply(.brightness, intensity: 0.5, to: testImage)
        XCTAssertNotNil(result)
    }

    func testApplySmoothing() {
        let result = processor.apply(.smoothing, intensity: 0.5, to: testImage)
        XCTAssertNotNil(result)
    }

    func testApplyWhitening() {
        let result = processor.apply(.whitening, intensity: 0.5, to: testImage)
        XCTAssertNotNil(result)
    }

    func testApplyMultipleFilters() {
        let params = [
            FilterParameters(type: .brightness, intensity: 0.2),
            FilterParameters(type: .contrast, intensity: 0.1),
            FilterParameters(type: .saturation, intensity: 1.2),
        ]
        let result = processor.apply(params, to: testImage)
        XCTAssertNotNil(result)
    }

    func testApplyPreset() {
        let result = processor.applyPreset(.portrait, to: testImage)
        XCTAssertNotNil(result)
    }

    func testAllFilterTypes() {
        // Test that all filter types can be applied without crashing
        for type in BeautyFilterType.allCases where type != .lut {
            let params = FilterParameters(type: type, intensity: type.defaultIntensity)
            let _ = processor.apply(params, to: testImage)
        }
    }
}

// MARK: - LUTError Tests

final class LUTErrorTests: XCTestCase {

    func testErrorEquality() {
        XCTAssertEqual(LUTError.invalidFormat, LUTError.invalidFormat)
        XCTAssertEqual(LUTError.missingSize, LUTError.missingSize)
        XCTAssertEqual(LUTError.fileNotFound, LUTError.fileNotFound)
    }

    func testInsufficientDataEquality() {
        let error1 = LUTError.insufficientData(expected: 100, got: 50)
        let error2 = LUTError.insufficientData(expected: 100, got: 50)
        XCTAssertEqual(error1, error2)
    }
}

// MARK: - LUTFilter Tests

final class LUTFilterTests: XCTestCase {

    func testLUTCreation() {
        // Create a simple identity LUT
        let size = 2
        var rgbValues: [Float] = []
        for _ in 0..<(size * size * size) {
            rgbValues.append(contentsOf: [0.5, 0.5, 0.5])
        }
        let data = rgbValues.withUnsafeBufferPointer { Data(buffer: $0) }

        let lut = LUTFilter(lutData: data, size: size)
        XCTAssertEqual(lut.size, size)
        XCTAssertEqual(lut.intensity, 1.0)
    }

    func testInvalidCubeData() {
        let invalidData = Data("not a valid cube file".utf8)
        XCTAssertThrowsError(try LUTFilter.fromCubeData(invalidData))
    }

    func testMissingSizeCubeData() {
        let cubeContent = """
        TITLE "Test"
        0.0 0.0 0.0
        1.0 1.0 1.0
        """
        let data = Data(cubeContent.utf8)
        XCTAssertThrowsError(try LUTFilter.fromCubeData(data))
    }
}
