#if canImport(LocalAuthentication)
import LocalAuthentication

/// Biometric authentication wrapper using Apple's LocalAuthentication framework.
///
/// Inspired by Signal iOS's `LocalDeviceAuthentication`:
/// - Uses `.deviceOwnerAuthentication` (Face ID/Touch ID/passcode)
/// - Explicitly disables biometric reuse (`allowableReuseDuration = 0`)
/// - Per-context localized reasons via `UseCase` enum
public final class BiometricAuth {

    // MARK: - Types

    /// The type of biometric authentication available on the device.
    public enum AuthType {
        case none
        case touchID
        case faceID
        case opticID
    }

    /// Context-specific reasons for authentication prompts.
    public enum UseCase: String {
        case unlock = "Unlock the app"
        case authorizeTransaction = "Authorize transaction"
        case viewSensitiveData = "View sensitive data"
        case changeSettings = "Change security settings"
        case login = "Sign in"
    }

    public enum AuthError: Error, Equatable {
        case biometryNotAvailable
        case biometryNotEnrolled
        case passcodeNotSet
        case authenticationFailed
        case userCanceled
        case systemCanceled
        case lockout
        case unexpected(Int)

        init(nsError: NSError) {
            switch nsError.code {
            case LAError.biometryNotAvailable.rawValue:
                self = .biometryNotAvailable
            case LAError.biometryNotEnrolled.rawValue:
                self = .biometryNotEnrolled
            case LAError.passcodeNotSet.rawValue:
                self = .passcodeNotSet
            case LAError.authenticationFailed.rawValue:
                self = .authenticationFailed
            case LAError.userCancel.rawValue, LAError.appCancel.rawValue, LAError.systemCancel.rawValue:
                self = .userCanceled
            case LAError.biometryLockout.rawValue:
                self = .lockout
            default:
                self = .unexpected(nsError.code)
            }
        }
    }

    // MARK: - Properties

    private let context: LAContext

    // MARK: - Init

    public init() {
        self.context = LAContext()
    }

    // MARK: - Capability Detection

    /// Detect what type of biometric auth is available.
    public static func detectAuthType() -> AuthType {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }

        switch context.biometryType {
        case .touchID: return .touchID
        case .faceID: return .faceID
        case .opticID: return .opticID
        default: return .none
        }
    }

    /// Whether biometric authentication is available on this device.
    public static var isBiometryAvailable: Bool {
        detectAuthType() != .none
    }

    // MARK: - Authentication

    /// Authenticate the user with biometrics (or device passcode fallback).
    ///
    /// Signal pattern: `allowableReuseDuration = 0` to prevent biometric reuse.
    ///
    /// - Parameters:
    ///   - useCase: The context for the authentication prompt.
    ///   - completion: Called on the main thread with the result.
    public func authenticate(
        for useCase: UseCase = .unlock,
        completion: @escaping (Result<Void, AuthError>) -> Void
    ) {
        let context = LAContext()
        // Signal pattern: explicitly disable biometric reuse
        context.touchIDAuthenticationAllowableReuseDuration = 0

        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if let nsError = error as NSError? {
                completion(.failure(AuthError(nsError: nsError)))
            } else {
                completion(.failure(.biometryNotAvailable))
            }
            return
        }

        context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: useCase.rawValue
        ) { success, error in
            DispatchQueue.main.async {
                if success {
                    completion(.success(()))
                } else if let nsError = error as NSError? {
                    completion(.failure(AuthError(nsError: nsError)))
                } else {
                    completion(.failure(.authenticationFailed))
                }
            }
        }
    }

    /// Synchronous check if device owner authentication is available.
    public static func canAuthenticate() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }
}
#endif
