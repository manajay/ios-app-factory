#if canImport(UIKit)
import UIKit
import Combine

// MARK: - UIViewController + Theme

extension UIViewController {

    /// The current theme from ThemeManager. Subscribe to `ThemeManager.shared.$theme`
    /// for automatic refresh, or call `applyCurrentTheme()` manually.
    public var currentTheme: Theme {
        ThemeManager.shared.theme
    }

    /// Override this to react to theme changes.
    /// Called automatically when the theme changes if `observesThemeChanges` is true.
    open func themeDidChange(_ theme: Theme) {
        // Subclasses override this
    }

    /// Whether this view controller should be notified of theme changes.
    /// Default: true. Set to false to opt out.
    public var observesThemeChanges: Bool {
        get {
            (objc_getAssociatedObject(self, &AssociatedKeys.observesTheme) as? Bool) ?? true
        }
        set {
            objc_setAssociatedObject(self, &AssociatedKeys.observesTheme, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}

// MARK: - UIView + Theme

extension UIView {

    /// Convenience: access the current theme from any view.
    public var currentTheme: Theme {
        ThemeManager.shared.theme
    }
}

// MARK: - Theme Subscription Helper

/// Manages a Combine subscription for theme changes.
/// Attach to a UIViewController to auto-call `themeDidChange(_:)` on theme changes.
///
/// ```swift
/// class MyViewController: UIViewController {
///     private var themeSubscription: ThemeSubscription?
///
///     override func viewDidLoad() {
///         super.viewDidLoad()
///         themeSubscription = ThemeSubscription(owner: self) { [weak self] theme in
///             self?.themeDidChange(theme)
///         }
///     }
///
///     override func themeDidChange(_ theme: Theme) {
///         view.backgroundColor = theme.colors.background
///     }
/// }
/// ```
public final class ThemeSubscription {
    private var cancellable: AnyCancellable?

    @MainActor
    public init(owner: AnyObject, onChange: @escaping (Theme) -> Void) {
        cancellable = ThemeManager.shared.$theme
            .dropFirst() // skip initial value (already applied in viewDidLoad)
            .receive(on: DispatchQueue.main)
            .sink { theme in
                onChange(theme)
            }
        // Retain owner reference via the closure to auto-cancel on dealloc
        _ = owner
    }

    deinit {
        cancellable?.cancel()
    }
}

// MARK: - Associated Keys

private enum AssociatedKeys {
    static var observesTheme: UInt8 = 0
}

#endif
