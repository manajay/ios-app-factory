import Foundation

#if canImport(UIKit)
import UIKit
#endif

/// Extensions for UIKit components to support runtime language switching.
///
/// These extensions provide methods to automatically update UI text
/// when the language changes at runtime.

#if canImport(UIKit)

/// Protocol for views that need to update their text when language changes
public protocol Localizable: AnyObject {
    /// Update all localizable content
    func updateLocalization()
}

/// Extension to observe language changes
extension Localizable {
    /// Start observing language changes
    public func observeLanguageChanges() {
        NotificationCenter.default.addObserver(
            forName: LocalizationManager.languageDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateLocalization()
        }
    }
}

/// Localizable UILabel
public class LocalizableLabel: UILabel, Localizable {
    private var localizationKey: String?
    private var localizationTable: String?

    public func setLocalizedText(_ key: String, table: String? = nil) {
        self.localizationKey = key
        self.localizationTable = table
        updateLocalization()
        observeLanguageChanges()
    }

    public func updateLocalization() {
        guard let key = localizationKey else { return }
        text = LocalizationManager.shared.localized(key, table: localizationTable)
    }
}

/// Localizable UIButton
public class LocalizableButton: UIButton, Localizable {
    private var localizationKey: String?
    private var localizationTable: String?

    public func setLocalizedTitle(_ key: String, table: String? = nil, for state: UIControl.State = .normal) {
        self.localizationKey = key
        self.localizationTable = table
        updateLocalization()
        observeLanguageChanges()
    }

    public func updateLocalization() {
        guard let key = localizationKey else { return }
        let text = LocalizationManager.shared.localized(key, table: localizationTable)
        setTitle(text, for: .normal)
    }
}

/// Localizable UITextField
public class LocalizableTextField: UITextField, Localizable {
    private var placeholderKey: String?
    private var localizationTable: String?

    public func setLocalizedPlaceholder(_ key: String, table: String? = nil) {
        self.placeholderKey = key
        self.localizationTable = table
        updateLocalization()
        observeLanguageChanges()
    }

    public func updateLocalization() {
        guard let key = placeholderKey else { return }
        placeholder = LocalizationManager.shared.localized(key, table: localizationTable)
    }
}

/// Localizable UITabBarItem
public class LocalizableTabBarController: UITabBarController, Localizable {
    private var tabKeys: [(String, String?)] = []

    public func setLocalizedTabItems(_ keys: [(String, String?)]) {
        self.tabKeys = keys
        updateLocalization()
        observeLanguageChanges()
    }

    public func updateLocalization() {
        guard let items = tabBar.items else { return }
        for (index, keyPair) in tabKeys.enumerated() where index < items.count {
            let (key, table) = keyPair
            items[index].title = LocalizationManager.shared.localized(key, table: table)
        }
    }
}

#endif
