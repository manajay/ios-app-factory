import XCTest
@testable import ColorManagement

final class ColorSpaceManagerTests: XCTestCase {
    var manager: ColorSpaceManager!

    override func setUp() {
        super.setUp()
        manager = ColorSpaceManager()
    }

    override func tearDown() {
        manager = nil
        super.tearDown()
    }

    // MARK: - Display Capability Tests

    func testSDRDisplayCapability() {
        let capability = DisplayCapability.sdr

        XCTAssertEqual(capability.edrHeadroom, 1.0)
        XCTAssertFalse(capability.supportsHDR10)
        XCTAssertFalse(capability.supportsHLG)
        XCTAssertFalse(capability.supportsDolbyVision)
        XCTAssertEqual(capability.maxColorSpace, .rec709)
    }

    func testCustomDisplayCapability() {
        let capability = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: false,
            maxColorSpace: .hdr10
        )

        XCTAssertEqual(capability.edrHeadroom, 4.0)
        XCTAssertTrue(capability.supportsHDR10)
        XCTAssertTrue(capability.supportsHLG)
        XCTAssertFalse(capability.supportsDolbyVision)
        XCTAssertEqual(capability.maxColorSpace, .hdr10)
    }

    // MARK: - Strategy Resolution Tests

    func testRec709AlwaysPassthrough() {
        let sdrDisplay = DisplayCapability.sdr
        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: true,
            maxColorSpace: .dolbyVision
        )

        // SDR content on SDR display
        let strategy1 = manager.resolveStrategy(
            for: .rec709,
            display: sdrDisplay,
            preferred: .auto
        )
        XCTAssertEqual(strategy1, .passthrough)

        // SDR content on HDR display
        let strategy2 = manager.resolveStrategy(
            for: .rec709,
            display: hdrDisplay,
            preferred: .auto
        )
        XCTAssertEqual(strategy2, .passthrough)
    }

    func testHDR10OnSDRDisplayTonemaps() {
        let sdrDisplay = DisplayCapability.sdr

        let strategy = manager.resolveStrategy(
            for: .hdr10,
            display: sdrDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .tonemap)
    }

    func testHDR10OnHDR10DisplayPassthrough() {
        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: false,
            supportsDolbyVision: false,
            maxColorSpace: .hdr10
        )

        let strategy = manager.resolveStrategy(
            for: .hdr10,
            display: hdrDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .passthrough)
    }

    func testHLGOnSDRDisplayTonemaps() {
        let sdrDisplay = DisplayCapability.sdr

        let strategy = manager.resolveStrategy(
            for: .hlg,
            display: sdrDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .tonemap)
    }

    func testDolbyVisionOnNonDVDisplayTonemaps() {
        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: false, // No Dolby Vision support
            maxColorSpace: .hdr10
        )

        let strategy = manager.resolveStrategy(
            for: .dolbyVision,
            display: hdrDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .tonemap)
    }

    func testDolbyVisionOnDVDisplayPassthrough() {
        let dvDisplay = DisplayCapability(
            edrHeadroom: 10.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: true,
            maxColorSpace: .dolbyVision
        )

        let strategy = manager.resolveStrategy(
            for: .dolbyVision,
            display: dvDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .passthrough)
    }

    func testExplicitTonemapPreference() {
        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: true,
            maxColorSpace: .dolbyVision
        )

        // Even with HDR display, if user prefers tonemap, use tonemap
        let strategy = manager.resolveStrategy(
            for: .hdr10,
            display: hdrDisplay,
            preferred: .tonemap
        )

        XCTAssertEqual(strategy, .tonemap)
    }

    func testExplicitConvertPreference() {
        let hdrDisplay = DisplayCapability(
            edrHeadroom: 4.0,
            supportsHDR10: true,
            supportsHLG: true,
            supportsDolbyVision: true,
            maxColorSpace: .dolbyVision
        )

        let strategy = manager.resolveStrategy(
            for: .hdr10,
            display: hdrDisplay,
            preferred: .convert
        )

        XCTAssertEqual(strategy, .convert)
    }

    func testRec2020SDROnSDRDisplayConverts() {
        let sdrDisplay = DisplayCapability.sdr

        let strategy = manager.resolveStrategy(
            for: .rec2020SDR,
            display: sdrDisplay,
            preferred: .auto
        )

        // Wide gamut SDR on SDR display needs conversion
        XCTAssertEqual(strategy, .convert)
    }

    func testRec2020SDROnWideGamutDisplayPassthrough() {
        let wideGamutDisplay = DisplayCapability(
            edrHeadroom: 1.0,
            supportsHDR10: false,
            supportsHLG: false,
            supportsDolbyVision: false,
            maxColorSpace: .rec2020SDR // Supports wide gamut
        )

        let strategy = manager.resolveStrategy(
            for: .rec2020SDR,
            display: wideGamutDisplay,
            preferred: .auto
        )

        XCTAssertEqual(strategy, .passthrough)
    }

    // MARK: - ColorSpace Enum Tests

    func testColorSpaceRawValues() {
        XCTAssertEqual(ColorSpace.rec709.rawValue, "rec709")
        XCTAssertEqual(ColorSpace.rec2020SDR.rawValue, "rec2020SDR")
        XCTAssertEqual(ColorSpace.hdr10.rawValue, "hdr10")
        XCTAssertEqual(ColorSpace.hlg.rawValue, "hlg")
        XCTAssertEqual(ColorSpace.dolbyVision.rawValue, "dolbyVision")
    }

    func testColorSpaceCodable() throws {
        let original = ColorSpace.hdr10
        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ColorSpace.self, from: encoded)
        XCTAssertEqual(decoded, original)
    }

    // MARK: - HDRStrategy Enum Tests

    func testHDRStrategyRawValues() {
        XCTAssertEqual(HDRStrategy.auto.rawValue, "auto")
        XCTAssertEqual(HDRStrategy.passthrough.rawValue, "passthrough")
        XCTAssertEqual(HDRStrategy.tonemap.rawValue, "tonemap")
        XCTAssertEqual(HDRStrategy.convert.rawValue, "convert")
    }

    func testHDRStrategyCodable() throws {
        let original = HDRStrategy.tonemap
        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HDRStrategy.self, from: encoded)
        XCTAssertEqual(decoded, original)
    }
}
