import Combine

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Theme preference — controls which built-in theme variant is active.
public enum ThemePreference: String, CaseIterable, Sendable, Equatable {
    case system
    case light
    case dark
}

/// Manages the active theme and notifies observers on changes.
///
/// The ThemeManager resolves the active theme from:
/// 1. A custom theme set via `setTheme(_:)` (overrides preference)
/// 2. The `ThemePreference` (system/light/dark → defaultLight/defaultDark)
///
/// Usage:
/// ```swift
/// // Basic: just switch light/dark
/// ThemeManager.shared.setPreference(.dark)
///
/// // Advanced: custom theme
/// let brand = Theme.defaultLight.withUpdated(\.colors.primary, .systemRed)
/// ThemeManager.shared.setTheme(brand)
///
/// // Observe changes
/// ThemeManager.shared.$theme
///     .sink { theme in view.applyTheme(theme) }
///     .store(in: bag)
/// ```
@MainActor
public final class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()

    // MARK: - Published Properties

    @Published public private(set) var preference: ThemePreference
    @Published public private(set) var theme: Theme
    @Published public private(set) var isCustomTheme: Bool

    // MARK: - Private

    private var customLightTheme: Theme?
    private var customDarkTheme: Theme?

    // MARK: - Init

    public init(
        preference: ThemePreference = .system,
        lightTheme: Theme = .defaultLight,
        darkTheme: Theme = .defaultDark
    ) {
        self.preference = preference
        self.customLightTheme = lightTheme
        self.customDarkTheme = darkTheme
        self.isCustomTheme = false
        self.theme = Self.resolveTheme(
            preference: preference,
            customLight: lightTheme,
            customDark: darkTheme
        )
    }

    // MARK: - Preference

    public func setPreference(_ preference: ThemePreference) {
        guard preference != self.preference else { return }
        self.preference = preference
        refreshTheme()
        applyToAllWindows()
    }

    // MARK: - Custom Theme

    /// Set a single custom theme that overrides preference-based selection.
    /// Pass `nil` to revert to preference-based theme selection.
    public func setTheme(_ theme: Theme?) {
        if let theme = theme {
            self.theme = theme
            self.isCustomTheme = true
        } else {
            self.isCustomTheme = false
            refreshTheme()
        }
        applyToAllWindows()
    }

    /// Set custom light and dark themes (used by preference-based selection).
    public func setThemes(light: Theme, dark: Theme) {
        self.customLightTheme = light
        self.customDarkTheme = dark
        if !isCustomTheme {
            refreshTheme()
            applyToAllWindows()
        }
    }

    // MARK: - Convenience

    public var lightTheme: Theme { customLightTheme ?? .defaultLight }
    public var darkTheme: Theme { customDarkTheme ?? .defaultDark }

    // MARK: - Window Application

    public func applyToAllWindows() {
        #if canImport(UIKit)
        let application = UIApplication.shared
        let style: UIUserInterfaceStyle
        switch preference {
        case .system: style = .unspecified
        case .light: style = .light
        case .dark: style = .dark
        }
        for scene in application.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            windowScene.windows.forEach { $0.overrideUserInterfaceStyle = style }
        }
        #elseif canImport(AppKit)
        let appearance: NSAppearance?
        switch preference {
        case .system: appearance = nil
        case .light: appearance = NSAppearance(named: .aqua)
        case .dark: appearance = NSAppearance(named: .darkAqua)
        }
        NSApplication.shared.windows.forEach { $0.appearance = appearance }
        #endif
    }

    // MARK: - Private

    private func refreshTheme() {
        theme = Self.resolveTheme(
            preference: preference,
            customLight: customLightTheme,
            customDark: customDarkTheme
        )
    }

    private static func resolveTheme(
        preference: ThemePreference,
        customLight: Theme?,
        customDark: Theme?
    ) -> Theme {
        let isDark: Bool
        switch preference {
        case .light: isDark = false
        case .dark: isDark = true
        case .system:
            #if canImport(UIKit)
            isDark = UITraitCollection.current.userInterfaceStyle == .dark
            #elseif canImport(AppKit)
            isDark = NSAppearance.currentDrawing()
                .bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            #else
            isDark = false
            #endif
        }
        return isDark
            ? (customDark ?? .defaultDark)
            : (customLight ?? .defaultLight)
    }
}

#if canImport(SwiftUI)
import SwiftUI

public extension ThemePreference {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
#endif
