import Combine

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public enum ThemePreference: String, CaseIterable, Sendable {
    case system
    case light
    case dark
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

@MainActor
public final class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()

    @Published public private(set) var preference: ThemePreference

    public init(preference: ThemePreference = .system) {
        self.preference = preference
    }

    public func setPreference(_ preference: ThemePreference) {
        guard preference != self.preference else { return }
        self.preference = preference
        applyToAllWindows()
    }

    #if canImport(UIKit)
    public var interfaceStyle: UIUserInterfaceStyle {
        switch preference {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }

    public func apply(to window: UIWindow) {
        window.overrideUserInterfaceStyle = interfaceStyle
    }

    public func applyToAllWindows() {
        let application = UIApplication.shared
        for scene in application.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            windowScene.windows.forEach(apply)
        }
    }
    #elseif canImport(AppKit)
    public var appearance: NSAppearance? {
        switch preference {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    public func apply(to window: NSWindow) {
        window.appearance = appearance
    }

    public func applyToAllWindows() {
        NSApplication.shared.windows.forEach(apply)
    }
    #endif
}
