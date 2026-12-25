#if canImport(UIKit)
import UIKit
import Combine
import SecurityKit
import DI

/// Login screen — demonstrates BiometricAuth + secure password entry.
///
/// Patterns shown:
/// - BiometricAuth for Face ID / Touch ID login
/// - ScreenshotBlocker on sensitive login screen
/// - SecureTextField that blocks paste/copy on password field
/// - ScreenshotBlocker.createSecureOverlay for the password text field
final class LoginViewController: UIViewController {

    // MARK: - Properties

    private let viewModel = LoginViewModel()
    private var cancellables = Set<AnyCancellable>()

    // UI
    private var biometricButton: UIButton!
    private var passwordField: SecureTextField!
    private var loginButton: UIButton!
    private var statusLabel: UILabel!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()

        // Block screenshots on login screen (sensitive data)
        ScreenshotBlocker.protectView(view)
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "Secure Login"

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 20
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        // Logo / title
        let titleLabel = UILabel()
        titleLabel.text = "BankingApp"
        titleLabel.font = .systemFont(ofSize: 28, weight: .bold)
        titleLabel.textAlignment = .center
        stack.addArrangedSubview(titleLabel)

        let spacer = UIView()
        spacer.heightAnchor.constraint(equalToConstant: 40).isActive = true
        stack.addArrangedSubview(spacer)

        // Biometric button
        biometricButton = UIButton(type: .system)
        let biometricType = viewModel.biometricType
        switch biometricType {
        case .faceID:
            biometricButton.setTitle("Login with Face ID", for: .normal)
        case .touchID:
            biometricButton.setTitle("Login with Touch ID", for: .normal)
        default:
            biometricButton.setTitle("Biometric Login", for: .normal)
            biometricButton.isEnabled = false
        }
        biometricButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
        biometricButton.addTarget(self, action: #selector(biometricTapped), for: .touchUpInside)
        stack.addArrangedSubview(biometricButton)

        // Divider
        let divider = UIView()
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
        divider.backgroundColor = .separator
        stack.addArrangedSubview(divider)

        // password field — uses SecureTextField to block paste/copy
        passwordField = SecureTextField(frame: .zero)
        passwordField.placeholder = "Enter password"
        passwordField.isSecureTextEntry = true
        passwordField.allowsPaste = false  // Prevent paste attacks
        passwordField.borderStyle = .roundedRect
        passwordField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        stack.addArrangedSubview(passwordField)

        // Login button
        loginButton = UIButton(type: .system)
        loginButton.setTitle("Login", for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        loginButton.addTarget(self, action: #selector(loginTapped), for: .touchUpInside)
        stack.addArrangedSubview(loginButton)

        // Status label
        statusLabel = UILabel()
        statusLabel.textAlignment = .center
        statusLabel.textColor = .secondaryLabel
        statusLabel.font = .systemFont(ofSize: 14)
        stack.addArrangedSubview(statusLabel)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
        ])
    }

    // MARK: - Bindings

    private func setupBindings() {
        viewModel.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateUI(for: state)
            }
            .store(in: &cancellables)
    }

    private func updateUI(for state: LoginViewModel.LoginState) {
        switch state {
        case .idle:
            biometricButton.isEnabled = viewModel.isBiometricAvailable
            loginButton.isEnabled = true
            statusLabel.text = ""
        case .authenticating:
            biometricButton.isEnabled = false
            loginButton.isEnabled = false
            statusLabel.text = "Authenticating..."
        case .needsPassword(let reason):
            biometricButton.isEnabled = false
            loginButton.isEnabled = true
            statusLabel.text = reason
            passwordField.becomeFirstResponder()
        case .loggedIn:
            navigateToHome()
        case .error(let message):
            biometricButton.isEnabled = viewModel.isBiometricAvailable
            loginButton.isEnabled = true
            statusLabel.text = message
            statusLabel.textColor = .systemRed
        }
    }

    // MARK: - Actions

    @objc private func biometricTapped() {
        viewModel.loginWithBiometric()
    }

    @objc private func loginTapped() {
        guard let password = passwordField.text else { return }
        viewModel.loginWithpassword(password)
    }

    // MARK: - Navigation

    private func navigateToHome() {
        let homeVC = HomeViewController()
        navigationController?.setViewControllers([homeVC], animated: true)
    }
}
#endif
