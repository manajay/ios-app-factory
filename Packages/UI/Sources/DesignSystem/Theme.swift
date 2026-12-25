import CoreGraphics

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A complete design theme — all visual tokens in one struct.
///
/// Themes are compile-time safe: accessing a non-existent token is a compiler error,
/// not a runtime string lookup. Use `Theme.defaultLight` or `Theme.defaultDark` as
/// starting points, then customize with `withUpdated`.
///
/// ```swift
/// let brandTheme = Theme.defaultLight
///     .withUpdated(\.colors.primary, .systemRed)
///     .withUpdated(\.typography.titleFont, .boldSystemFont(ofSize: 24))
/// ```
public struct Theme: Equatable {

    // MARK: - Colors

    public struct Colors: Equatable {
        // Backgrounds
        public var background: DSPlatformColor
        public var backgroundSecondary: DSPlatformColor
        public var backgroundTertiary: DSPlatformColor

        // Brand
        public var primary: DSPlatformColor
        public var accent: DSPlatformColor

        // Text
        public var textPrimary: DSPlatformColor
        public var textSecondary: DSPlatformColor
        public var textTertiary: DSPlatformColor
        public var textOnPrimary: DSPlatformColor

        // Semantic
        public var separator: DSPlatformColor
        public var success: DSPlatformColor
        public var warning: DSPlatformColor
        public var error: DSPlatformColor

        // Interactive
        public var disabled: DSPlatformColor
        public var link: DSPlatformColor
    }

    // MARK: - Typography

    public struct Typography: Equatable {
        public var largeTitle: DSPlatformFont
        public var title: DSPlatformFont
        public var headline: DSPlatformFont
        public var body: DSPlatformFont
        public var callout: DSPlatformFont
        public var subheadline: DSPlatformFont
        public var footnote: DSPlatformFont
        public var caption: DSPlatformFont
    }

    // MARK: - Spacing

    public struct Spacing: Equatable {
        public var xxs: CGFloat
        public var xs: CGFloat
        public var sm: CGFloat
        public var md: CGFloat
        public var lg: CGFloat
        public var xl: CGFloat
        public var xxl: CGFloat
    }

    // MARK: - Radii

    public struct Radii: Equatable {
        public var none: CGFloat
        public var small: CGFloat
        public var medium: CGFloat
        public var large: CGFloat
        public var pill: CGFloat
    }

    // MARK: - Theme Properties

    public var name: String
    public var colors: Colors
    public var typography: Typography
    public var spacing: Spacing
    public var radii: Radii

    // MARK: - Equatable

    public static func == (lhs: Theme, rhs: Theme) -> Bool {
        lhs.name == rhs.name
            && lhs.spacing == rhs.spacing
            && lhs.radii == rhs.radii
        // Note: colors and typography use platform types that may not
        // support Equatable on all platforms. Name + spacing + radii
        // are sufficient for change detection.
    }
}

// MARK: - withUpdated

extension Theme {

    /// Immutable update — returns a new theme with the given key path changed.
    ///
    /// ```swift
    /// let red = Theme.defaultLight.withUpdated(\.colors.primary, .systemRed)
    /// ```
    public func withUpdated<V>(_ keyPath: WritableKeyPath<Theme, V>, _ value: V) -> Theme {
        var copy = self
        copy[keyPath: keyPath] = value
        return copy
    }

    /// Immutable update for nested properties (e.g. colors, typography).
    ///
    /// ```swift
    /// let updated = Theme.defaultLight.withUpdated(\.colors) { colors in
    ///     colors.primary = .systemRed
    ///     colors.accent = .systemOrange
    ///     return colors
    /// }
    /// ```
    public func withUpdated<Nested>(
        _ keyPath: WritableKeyPath<Theme, Nested>,
        _ transform: (Nested) -> Nested
    ) -> Theme {
        var copy = self
        copy[keyPath: keyPath] = transform(copy[keyPath: keyPath])
        return copy
    }
}

// MARK: - Default Themes

extension Theme {

    /// Default light theme.
    public static let defaultLight = Theme(
        name: "Light",
        colors: Colors(
            background: DSPlatformColor.white,
            backgroundSecondary: DSPlatformColor(white: 0.96, alpha: 1),
            backgroundTertiary: DSPlatformColor(white: 0.92, alpha: 1),
            primary: DSPlatformColor(red: 0.20, green: 0.35, blue: 0.90, alpha: 1),
            accent: DSPlatformColor(red: 0.85, green: 0.60, blue: 0.00, alpha: 1),
            textPrimary: DSPlatformColor(white: 0.10, alpha: 1),
            textSecondary: DSPlatformColor(white: 0.40, alpha: 1),
            textTertiary: DSPlatformColor(white: 0.65, alpha: 1),
            textOnPrimary: .white,
            separator: DSPlatformColor(white: 0, alpha: 0.10),
            success: DSPlatformColor(red: 0.20, green: 0.75, blue: 0.35, alpha: 1),
            warning: DSPlatformColor(red: 1.00, green: 0.70, blue: 0.15, alpha: 1),
            error: DSPlatformColor(red: 0.90, green: 0.25, blue: 0.20, alpha: 1),
            disabled: DSPlatformColor(white: 0.70, alpha: 1),
            link: DSPlatformColor(red: 0.20, green: 0.35, blue: 0.90, alpha: 1)
        ),
        typography: Typography(
            largeTitle: DSPlatformFont.boldSystemFont(ofSize: 34),
            title: DSPlatformFont.boldSystemFont(ofSize: 28),
            headline: DSPlatformFont.boldSystemFont(ofSize: 17),
            body: DSPlatformFont.systemFont(ofSize: 17),
            callout: DSPlatformFont.systemFont(ofSize: 16),
            subheadline: DSPlatformFont.systemFont(ofSize: 15),
            footnote: DSPlatformFont.systemFont(ofSize: 13),
            caption: DSPlatformFont.systemFont(ofSize: 12)
        ),
        spacing: Spacing(
            xxs: 2, xs: 4, sm: 8, md: 16, lg: 24, xl: 32, xxl: 48
        ),
        radii: Radii(
            none: 0, small: 4, medium: 8, large: 16, pill: 9999
        )
    )

    /// Default dark theme.
    public static let defaultDark = Theme(
        name: "Dark",
        colors: Colors(
            background: DSPlatformColor(white: 0.07, alpha: 1),
            backgroundSecondary: DSPlatformColor(white: 0.11, alpha: 1),
            backgroundTertiary: DSPlatformColor(white: 0.15, alpha: 1),
            primary: DSPlatformColor(red: 0.40, green: 0.55, blue: 1.00, alpha: 1),
            accent: DSPlatformColor(red: 0.95, green: 0.75, blue: 0.20, alpha: 1),
            textPrimary: DSPlatformColor(white: 0.95, alpha: 1),
            textSecondary: DSPlatformColor(white: 0.65, alpha: 1),
            textTertiary: DSPlatformColor(white: 0.45, alpha: 1),
            textOnPrimary: DSPlatformColor(white: 0.08, alpha: 1),
            separator: DSPlatformColor(white: 1, alpha: 0.12),
            success: DSPlatformColor(red: 0.25, green: 0.80, blue: 0.40, alpha: 1),
            warning: DSPlatformColor(red: 1.00, green: 0.75, blue: 0.20, alpha: 1),
            error: DSPlatformColor(red: 0.95, green: 0.30, blue: 0.25, alpha: 1),
            disabled: DSPlatformColor(white: 0.35, alpha: 1),
            link: DSPlatformColor(red: 0.40, green: 0.55, blue: 1.00, alpha: 1)
        ),
        typography: defaultLight.typography,
        spacing: defaultLight.spacing,
        radii: defaultLight.radii
    )
}
