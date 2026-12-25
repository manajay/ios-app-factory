import Foundation
import Combine
import SecurityKit

/// Login view model — handles biometric auth and password verification.
///
/// Demonstrates BiometricAuth integration:
/// 1. Check if biometric auth is available
/// 2. Authenticate with Face ID / Touch ID
/// 3. Fall back to password entry on failure
final class LoginViewModel {

    // MARK: - State

    enum LoginState: Equatable {
        case idle
        case authenticating
        case needsPassword(reason: String)
        case loggedIn
        case error(String)
    }

    @Published var state: LoginState = .idle
    @Published var biometricType: BiometricAuth.AuthType = .none
    @Published var isBiometricAvailable: Bool = false

    // MARK: - Dependencies

    private let biometricAuth = BiometricAuth()

    // MARK: - Init

    init() {
        detectBiometric()
    }

    // MARK: - Actions

    /// Attempt biometric login.
    func loginWithBiometric() {
        state = .authenticating

        biometricAuth.authenticate(for: .login) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.state = .loggedIn
                case .failure(let error):
                    switch error {
                    case .userCanceled, .systemCanceled:
                        self?.state = .idle
                    case .biometryNotAvailable, .biometryNotEnrolled:
                        self?.state = .needsPassword(reason: "Biometric not available")
                    default:
                        self?.state = .error("\(error)")
                    }
                }
            }
        }
    }

    /// Login with password (fallback or primary).
    func loginWithpassword(_ password: String) {
        guard !password.isEmpty else {
            state = .error("Please enter your password")
            return
        }

        state = .authenticating

        // In production: send hashed password to server via signed request
        // For demo: accept any non-empty password
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.state = .loggedIn
        }
    }

    // MARK: - Private

    private func detectBiometric() {
        biometricType = BiometricAuth.detectAuthType()
        isBiometricAvailable = BiometricAuth.canAuthenticate()
    }
}
