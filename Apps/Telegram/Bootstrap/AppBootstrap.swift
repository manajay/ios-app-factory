import Foundation
import DI
import Localization

/// App bootstrap - demonstrates wiring all systems together.
///
/// This file shows how the Telegram reference app initializes:
/// 1. Localization setup
/// 2. Plugin registration and loading
/// 3. Feature module registration and activation
/// 4. Widget registration
final class AppBootstrap {

    static let shared = AppBootstrap()

    private let context = AppContext.shared
    private let pluginManager = PluginManager.shared
    private let localization = LocalizationManager.shared

    func bootstrap() {
        print("[AppBootstrap] Starting...")

        // 1. Setup localization
        setupLocalization()

        // 2. Register and load plugins
        setupPlugins()

        // 3. Register and activate feature modules
        setupFeatureModules()

        // 4. Register widgets
        setupWidgets()

        print("[AppBootstrap] Complete")
    }

    // MARK: - Localization

    private func setupLocalization() {
        localization.setup(supportedLanguages: ["en", "zh-Hans", "ja", "ko"])

        // Observe language changes
        localization.languageChanged.subscribe { [weak self] newLang in
            print("[AppBootstrap] Language changed to: \(newLang)")
            self?.notifyAllPluginsLanguageChanged()
        }.dispose(in: bag)

        let bag = DisposeBag()
        // Store bag reference...
        print("[AppBootstrap] Localization configured: \(localization.supportedLanguageList)")
    }

    // MARK: - Plugins

    private func setupPlugins() {
        // Register plugins with configuration
        try? pluginManager.register(
            CrashReporterPlugin(),
            configuration: ["enabled": true]
        )

        try? pluginManager.register(
            AnalyticsPlugin(),
            configuration: ["enabled": true, "provider": "firebase"]
        )

        // Load all plugins (respects priority and dependencies)
        try? pluginManager.loadAll()

        print("[AppBootstrap] Plugins loaded: \(pluginManager.loadedIdentifiers)")

        // Track bootstrap event
        pluginManager.broadcast(PluginMessage(
            type: "track",
            sender: "bootstrap",
            payload: ["event": "app_launch", "properties": ["bootstrap_time": Date()]]
        ))
    }

    // MARK: - Feature Modules

    private func setupFeatureModules() {
        // Register feature modules
        try? context.registerModule(ChatModule())
        try? context.registerModule(FeedModule())

        // Activate all modules
        try? context.activateAllModules()

        print("[AppBootstrap] Modules activated: \(AppContext.shared.isModuleActivated("chat") ? "chat" : "none")")
    }

    // MARK: - Widgets

    private func setupWidgets() {
        let registry = WidgetRegistry.shared

        // Register widgets
        try? registry.register(StatsWidget())

        // Load widgets
        try? registry.load("stats", configuration: ["refreshInterval": 300.0])

        print("[AppBootstrap] Widgets loaded: \(registry.loadedIdentifiers)")
    }

    // MARK: - Helpers

    private func notifyAllPluginsLanguageChanged() {
        let lang = localization.currentLanguage
        pluginManager.broadcast(PluginMessage(
            type: "languageChanged",
            sender: "bootstrap",
            payload: ["language": lang]
        ))
    }
}

// Note: DisposeBag import from ReactiveKit
import ReactiveKit
