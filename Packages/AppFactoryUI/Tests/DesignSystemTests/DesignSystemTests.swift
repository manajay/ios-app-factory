import XCTest
@testable import DesignSystem

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

final class DesignSystemTests: XCTestCase {

    func testSpacingScale() {
        XCTAssertEqual(DS.Spacing.xs, 4)
        XCTAssertEqual(DS.Spacing.sm, 8)
        XCTAssertEqual(DS.Spacing.md, 16)
        XCTAssertEqual(DS.Spacing.lg, 24)
        XCTAssertEqual(DS.Spacing.xl, 32)
        XCTAssertEqual(DS.Spacing.xxl, 48)
    }

    func testRadiusScale() {
        XCTAssertEqual(DS.Radius.sm, 4)
        XCTAssertEqual(DS.Radius.md, 8)
        XCTAssertEqual(DS.Radius.lg, 12)
        XCTAssertEqual(DS.Radius.xl, 16)
        XCTAssertEqual(DS.Radius.xxl, 24)
        XCTAssertEqual(DS.Radius.pill, 999)
    }

    func testTypographySizes() {
        XCTAssertEqual(DS.Typography.largeTitle.pointSize, 34)
        XCTAssertEqual(DS.Typography.title1.pointSize, 28)
        XCTAssertEqual(DS.Typography.title2.pointSize, 22)
        XCTAssertEqual(DS.Typography.headline.pointSize, 17)
        XCTAssertEqual(DS.Typography.body.pointSize, 17)
        XCTAssertEqual(DS.Typography.caption1.pointSize, 12)
    }

    @MainActor
    func testThemeManagerUpdatesPreference() {
        let manager = ThemeManager()
        XCTAssertEqual(manager.preference, .system)

        manager.setPreference(.dark)
        XCTAssertEqual(manager.preference, .dark)

        manager.setPreference(.light)
        XCTAssertEqual(manager.preference, .light)
    }

    func testPrimaryColorAdaptsToAppearance() {
        #if canImport(UIKit)
        let light = DS.Color.primary.resolvedColor(
            with: UITraitCollection(userInterfaceStyle: .light)
        )
        let dark = DS.Color.primary.resolvedColor(
            with: UITraitCollection(userInterfaceStyle: .dark)
        )
        XCTAssertNotEqual(light, dark)
        #elseif canImport(AppKit)
        func resolvedRed(_ appearance: NSAppearance) -> CGFloat {
            var red: CGFloat = 0
            appearance.performAsCurrentDrawingAppearance {
                red = DS.Color.primary.usingColorSpace(.sRGB)?.redComponent ?? 0
            }
            return red
        }

        let light = resolvedRed(NSAppearance(named: .aqua)!)
        let dark = resolvedRed(NSAppearance(named: .darkAqua)!)
        XCTAssertNotEqual(light, dark)
        #endif
    }
}
