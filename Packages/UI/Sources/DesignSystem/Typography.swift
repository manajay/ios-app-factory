import CoreGraphics

extension DS {
    public enum Typography {
        public static var largeTitle: DSPlatformFont {
            DS.font(size: 34, weight: .bold)
        }

        public static var title1: DSPlatformFont {
            DS.font(size: 28, weight: .bold)
        }

        public static var title2: DSPlatformFont {
            DS.font(size: 22, weight: .semibold)
        }

        public static var title3: DSPlatformFont {
            DS.font(size: 20, weight: .semibold)
        }

        public static var headline: DSPlatformFont {
            DS.font(size: 17, weight: .semibold)
        }

        public static var body: DSPlatformFont {
            DS.font(size: 17, weight: .regular)
        }

        public static var callout: DSPlatformFont {
            DS.font(size: 16, weight: .regular)
        }

        public static var subheadline: DSPlatformFont {
            DS.font(size: 15, weight: .regular)
        }

        public static var footnote: DSPlatformFont {
            DS.font(size: 13, weight: .regular)
        }

        public static var caption1: DSPlatformFont {
            DS.font(size: 12, weight: .regular)
        }

        public static var caption2: DSPlatformFont {
            DS.font(size: 11, weight: .regular)
        }
    }
}
