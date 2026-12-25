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

    // MARK: - Theme Struct Tests

    @MainActor
    func testDefaultLightTheme() {
        let theme = Theme.defaultLight
        XCTAssertEqual(theme.name, "Light")
        XCTAssertEqual(theme.spacing.md, 16)
        XCTAssertEqual(theme.radii.medium, 8)
        XCTAssertEqual(theme.typography.body.pointSize, 17)
    }

    @MainActor
    func testDefaultDarkTheme() {
        let theme = Theme.defaultDark
        XCTAssertEqual(theme.name, "Dark")
    }

    func testWithUpdatedColor() {
        let original = Theme.defaultLight
        let updated = original.withUpdated(\.colors.primary, DSPlatformColor.red)
        XCTAssertEqual(updated.colors.primary, DSPlatformColor.red)
        // Other colors unchanged
        XCTAssertEqual(updated.spacing, original.spacing)
    }

    func testWithUpdatedNested() {
        let updated = Theme.defaultLight.withUpdated(\.colors) { colors in
            var c = colors
            c.primary = DSPlatformColor.red
            c.accent = DSPlatformColor.orange
            return c
        }
        XCTAssertEqual(updated.colors.primary, DSPlatformColor.red)
        XCTAssertEqual(updated.colors.accent, DSPlatformColor.orange)
    }

    func testWithUpdatedSpacing() {
        let updated = Theme.defaultLight.withUpdated(\.spacing.md, 20)
        XCTAssertEqual(updated.spacing.md, 20)
        XCTAssertEqual(updated.spacing.lg, Theme.defaultLight.spacing.lg)
    }

    func testThemeEquatable() {
        let a = Theme.defaultLight
        let b = Theme.defaultLight
        XCTAssertEqual(a, b)

        let c = a.withUpdated(\.spacing.md, 99)
        XCTAssertNotEqual(a, c)
    }

    @MainActor
    func testThemeManagerCustomTheme() {
        let manager = ThemeManager()
        let custom = Theme.defaultLight.withUpdated(\.colors.primary, DSPlatformColor.red)

        XCTAssertFalse(manager.isCustomTheme)

        manager.setTheme(custom)
        XCTAssertTrue(manager.isCustomTheme)
        XCTAssertEqual(manager.theme.colors.primary, DSPlatformColor.red)

        manager.setTheme(nil)
        XCTAssertFalse(manager.isCustomTheme)
    }

    @MainActor
    func testThemeManagerCustomLightDark() {
        let customLight = Theme.defaultLight.withUpdated(\.name, "CustomLight")
        let customDark = Theme.defaultDark.withUpdated(\.name, "CustomDark")

        let manager = ThemeManager()
        manager.setThemes(light: customLight, dark: customDark)
        manager.setPreference(.light)
        XCTAssertEqual(manager.theme.name, "CustomLight")

        manager.setPreference(.dark)
        XCTAssertEqual(manager.theme.name, "CustomDark")
    }
}
