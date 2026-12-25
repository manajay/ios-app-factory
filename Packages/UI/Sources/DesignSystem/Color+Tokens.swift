import CoreGraphics

extension DS {
    public enum Color {

        // MARK: - Backgrounds

        public static let background = color(
            light: DSPlatformColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1),
            dark: DSPlatformColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
        )

        public static let backgroundSecondary = color(
            light: DSPlatformColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1),
            dark: DSPlatformColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        )

        // MARK: - Brand

        public static let primary = color(
            light: DSPlatformColor(red: 0.20, green: 0.35, blue: 0.90, alpha: 1),
            dark: DSPlatformColor(red: 0.40, green: 0.55, blue: 1.00, alpha: 1)
        )

        public static let accent = color(
            light: DSPlatformColor(red: 0.85, green: 0.60, blue: 0.00, alpha: 1),
            dark: DSPlatformColor(red: 0.95, green: 0.75, blue: 0.20, alpha: 1)
        )

        // MARK: - Text

        public static let textPrimary = color(
            light: DSPlatformColor(white: 0.10, alpha: 1),
            dark: DSPlatformColor(white: 0.95, alpha: 1)
        )

        public static let textSecondary = color(
            light: DSPlatformColor(white: 0.40, alpha: 1),
            dark: DSPlatformColor(white: 0.65, alpha: 1)
        )

        public static let textTertiary = color(
            light: DSPlatformColor(white: 0.65, alpha: 1),
            dark: DSPlatformColor(white: 0.45, alpha: 1)
        )

        public static let textOnPrimary = color(
            light: .white,
            dark: DSPlatformColor(white: 0.08, alpha: 1)
        )

        // MARK: - Semantic

        public static let separator = color(
            light: DSPlatformColor(white: 0.0, alpha: 0.10),
            dark: DSPlatformColor(white: 1.0, alpha: 0.12)
        )

        public static let success = DSPlatformColor(
            red: 0.20, green: 0.75, blue: 0.35, alpha: 1
        )
        public static let warning = DSPlatformColor(
            red: 1.00, green: 0.70, blue: 0.15, alpha: 1
        )
        public static let error = DSPlatformColor(
            red: 0.90, green: 0.25, blue: 0.20, alpha: 1
        )

        // MARK: - Interactive

        public static let disabled = color(
            light: DSPlatformColor(white: 0.70, alpha: 1),
            dark: DSPlatformColor(white: 0.35, alpha: 1)
        )
    }
}
