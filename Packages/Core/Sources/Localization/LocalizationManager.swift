import Foundation
import ReactiveKit

/// Runtime localization manager.
///
/// LocalizationManager provides:
/// - Runtime language switching without app restart
/// - String lookup with table support
/// - Reactive notifications when language changes
/// - Fallback chain (requested → preferred → base)
///
/// Usage:
/// ```swift
/// // Setup during app launch
/// LocalizationManager.shared.setup(supportedLanguages: ["en", "zh-Hans", "ja"])
///
/// // Get localized string
/// let text = LocalizationManager.shared.localized("chat.send", table: "Chat")
///
/// // Observe language changes
/// LocalizationManager.shared.languageChanged.subscribe { _ in
///     // Update UI
/// }
///
/// // Switch language at runtime
/// try LocalizationManager.shared.switchLanguage(to: "zh-Hans")
/// ```
public final class LocalizationManager {
    public static let shared = LocalizationManager()

    /// Notification name for language changes
    public static let languageDidChangeNotification = Notification.Name("LocalizationManager.languageDidChange")

    private var supportedLanguages: [String] = []
    private var currentLanguageCode: String
    private var bundles: [String: Bundle] = [:]
    private let lock = NSLock()

    /// Observable that fires when language changes
    public let languageChanged = Observable<String>("")

    /// Current language code (e.g., "en", "zh-Hans", "ja")
    public var currentLanguage: String {
        lock.lock()
        defer { lock.unlock() }
        return currentLanguageCode
    }

    /// All supported language codes
    public var supportedLanguageList: [String] {
        lock.lock()
        defer { lock.unlock() }
        return supportedLanguages
    }

    private init() {
        // Default to system language
        self.currentLanguageCode = Locale.preferredLanguages.first ?? "en"
    }

    /// Setup with supported languages
    /// - Parameter languages: Array of supported language codes (e.g., ["en", "zh-Hans", "ja"])
    public func setup(supportedLanguages languages: [String]) {
        lock.lock()
        defer { lock.unlock() }

        self.supportedLanguages = languages

        // Validate current language is supported, fallback to first supported
        if !languages.contains(currentLanguageCode) {
            let systemLang = Locale.preferredLanguages.first ?? "en"
            if languages.contains(systemLang) {
                currentLanguageCode = systemLang
            } else if let baseLang = languages.first(where: { systemLang.hasPrefix($0) }) {
                currentLanguageCode = baseLang
            } else {
                currentLanguageCode = languages.first ?? "en"
            }
        }
    }

    /// Register a bundle for a specific language
    /// - Parameters:
    ///   - language: Language code
    ///   - bundle: The bundle containing localized strings
    public func registerBundle(for language: String, bundle: Bundle) {
        lock.lock()
        defer { lock.unlock() }
        bundles[language] = bundle
    }

    /// Switch to a different language at runtime
    /// - Parameter languageCode: Target language code
    /// - Throws: If language is not supported
    public func switchLanguage(to languageCode: String) throws {
        lock.lock()
        guard supportedLanguages.contains(languageCode) || bundles[languageCode] != nil else {
            lock.unlock()
            throw LocalizationError.unsupportedLanguage(languageCode)
        }

        let previous = currentLanguageCode
        currentLanguageCode = languageCode
        lock.unlock()

        guard previous != languageCode else { return }

        // Notify observers
        languageChanged.value = languageCode
        NotificationCenter.default.post(
            name: LocalizationManager.languageDidChangeNotification,
            object: self,
            userInfo: ["language": languageCode, "previous": previous]
        )
    }

    /// Get a localized string
    /// - Parameters:
    ///   - key: The string key
    ///   - table: Optional table name (defaults to "Localizable")
    ///   - comment: Optional comment for translators
    /// - Returns: The localized string, or the key if not found
    public func localized(_ key: String, table: String? = nil, comment: String? = nil) -> String {
        lock.lock()
        let lang = currentLanguageCode
        let bundle = bundles[lang]
        lock.unlock()

        if let bundle = bundle {
            let result = bundle.localizedString(forKey: key, value: nil, table: table)
            if result != key {
                return result
            }
        }

        // Fallback: try Bundle.main
        let mainBundleResult = Bundle.main.localizedString(forKey: key, value: nil, table: table)
        if mainBundleResult != key {
            return mainBundleResult
        }

        // Return key as fallback
        return key
    }

    /// Get a localized string with format arguments
    public func localized(_ key: String, table: String? = nil, arguments: CVarArg...) -> String {
        let format = localized(key, table: table)
        return String(format: format, arguments: arguments)
    }

    /// Get the display name for a language code
    public func displayName(for languageCode: String) -> String {
        let locale = Locale(identifier: languageCode)
        return locale.localizedString(forIdentifier: languageCode) ?? languageCode
    }

    /// Check if a language is right-to-left
    public func isRTL(for languageCode: String) -> Bool {
        return Locale.characterDirection(forLanguage: languageCode) == .rightToLeft
    }
}

// MARK: - Errors

public enum LocalizationError: Error, Equatable {
    case unsupportedLanguage(String)
    case bundleNotFound(String)
}

extension LocalizationError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unsupportedLanguage(let lang):
            return "Language '\(lang)' is not supported"
        case .bundleNotFound(let lang):
            return "Bundle not found for language '\(lang)'"
        }
    }
}

// MARK: - Convenience

/// Global shorthand for localization
public func L(_ key: String, table: String? = nil) -> String {
    return LocalizationManager.shared.localized(key, table: table)
}

/// Localized string with arguments
public func Lf(_ key: String, table: String? = nil, _ arguments: CVarArg...) -> String {
    let format = LocalizationManager.shared.localized(key, table: table)
    return String(format: format, arguments: arguments)
}
