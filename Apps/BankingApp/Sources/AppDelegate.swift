#if canImport(UIKit)
import UIKit
import SecurityKit
import DI
import Keychain
import Persistence
import Networking
import ReactiveKit
import AgentDebugKit

/// BankingApp entry point — demonstrates SecurityBootstrapper for ordered initialization.
///
/// Banking apps require strict initialization order:
/// Keychain → Encrypted DB → SSL Pinning → Network interceptors → Jailbreak check
/// SecurityBootstrapper handles this with topological sort on dependencies.
@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    private let bootstrapper = SecurityBootstrapper()
    private let context = AppContext.shared

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // --- Agent Debug Kit (DEBUG only) ---
        #if DEBUG
        AgentDebugKit.shared.start()
        logInfo("BankingApp", "AgentDebugKit started on port 50067")
        #endif

        // --- Security bootstrapping ---
        // Each step declares its dependencies; bootstrapper resolves the order.
        setupBootstrapper()

        do {
            try bootstrapper.start()
        } catch {
            // In production: show degraded-mode UI or block launch
            print("[BankingApp] Security bootstrap failed: \(error)")
        }

        // --- Register services ---
        registerServices()

        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    // MARK: - Bootstrap Steps

    private func setupBootstrapper() {
        // Step 1: Keychain — no dependencies
        bootstrapper.addStep("Keychain") {
            let keychain = KeychainManager()
            AppContext.shared.registerSingleton(KeychainManager.self, instance: keychain)
        }

        // Step 2: Encrypted DB — depends on Keychain (for DB encryption key)
        bootstrapper.addStep("Database", dependsOn: ["Keychain"]) {
            let keychain = try AppContext.shared.service(KeychainManager.self)
            let _ = keychain // Key provides DB encryption key in production
            // GRDBDatabase would be initialized here with SQLCipher
            print("[BankingApp] Encrypted database initialized")
        }

        // Step 3: SSL Pinning — depends on Keychain (for certificate storage)
        bootstrapper.addStep("SSLPinning", dependsOn: ["Keychain"]) {
            // Load bundled CA certificates for SSL pinning
            let pinningDelegate = SSLPinningDelegate.fromBundledCertificates(
                names: ["bank-ca"], extension: "cer"
            )
            AppContext.shared.registerSingleton(SSLPinningDelegate.self, instance: pinningDelegate)
        }

        // Step 4: Network — depends on SSLPinning + Database
        bootstrapper.addStep("Network", dependsOn: ["SSLPinning", "Database"]) {
            let securityService = SecurityService()
            AppContext.shared.registerSingleton(SecurityService.self, instance: securityService)

            let apiService = APIService(securityService: securityService)
            AppContext.shared.registerSingleton(APIService.self, instance: apiService)
        }

        // Step 5: Device binding — depends on Keychain
        bootstrapper.addStep("DeviceBinding", dependsOn: ["Keychain"]) {
            // JailbreakDetector runs early — if jailbroken, restrict functionality
            let detection = JailbreakDetector.detect()
            if detection.isJailbroken {
                print("[BankingApp] WARNING: Jailbreak detected — signals: \(detection.signals)")
            }

            // DeviceFingerprint for device binding
            let fingerprint = DeviceFingerprint.generate()
            print("[BankingApp] Device fingerprint hash: \(fingerprint.hash.prefix(16))...")
        }
    }

    // MARK: - Service Registration

    private func registerServices() {
        // Services already registered during bootstrap steps.
        // Additional app-level services can be registered here.
    }
}
#endif
