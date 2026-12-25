import CoreGraphics

#if canImport(UIKit)
import UIKit
public typealias DSPlatformColor = UIColor
public typealias DSPlatformFont = UIFont
#elseif canImport(AppKit)
import AppKit
public typealias DSPlatformColor = NSColor
public typealias DSPlatformFont = NSFont
#endif

/// Root namespace for the design system.
/// Access tokens via `DS.Color.primary`, `DS.Spacing.md`, etc.
public enum DS {}

enum DSFontWeight {
    case regular
    case medium
    case semibold
    case bold
}

extension DS {
    static func color(light: DSPlatformColor, dark: DSPlatformColor) -> DSPlatformColor {
        #if canImport(UIKit)
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
        #else
        return NSColor(name: nil) { appearance in
            let darkAqua = NSAppearance.Name.darkAqua
            let match = appearance.bestMatch(from: [.aqua, darkAqua])
            return match == darkAqua ? dark : light
        }
        #endif
    }

    static func font(size: CGFloat, weight: DSFontWeight) -> DSPlatformFont {
        #if canImport(UIKit)
        let fontWeight: UIFont.Weight
        switch weight {
        case .regular: fontWeight = .regular
        case .medium: fontWeight = .medium
        case .semibold: fontWeight = .semibold
        case .bold: fontWeight = .bold
        }
        return .systemFont(ofSize: size, weight: fontWeight)
        #else
        let fontWeight: NSFont.Weight
        switch weight {
        case .regular: fontWeight = .regular
        case .medium: fontWeight = .medium
        case .semibold: fontWeight = .semibold
        case .bold: fontWeight = .bold
        }
        return .systemFont(ofSize: size, weight: fontWeight)
        #endif
    }
}
