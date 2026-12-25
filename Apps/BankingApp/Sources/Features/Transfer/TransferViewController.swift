#if canImport(UIKit)
import UIKit
import Combine
import SecurityKit

/// Transfer screen — demonstrates FormKit dynamic form rendering.
///
/// Demonstrates:
/// - FormSchema → dynamic UI generation (fields from JSON/backend)
/// - FormValidator → real-time + full-form validation
/// - SecurityKeyboardView integration for amount entry
/// - ScreenshotBlocker on transaction screen
final class TransferViewController: UIViewController {

    // MARK: - Properties

    private let viewModel = TransferViewModel()
    private var cancellables = Set<AnyCancellable>()
    private var fieldViews: [String: UIView] = [:]
    private var keyboardView: SecurityKeyboardView?

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()

        // Block screenshots on transaction screen
        ScreenshotBlocker.protectView(view)
    }

    // MARK: - UI Setup

    private func setupUI() {
        title = viewModel.schema.title
        view.backgroundColor = .systemBackground

        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        // Subtitle
        if let subtitle = viewModel.schema.subtitle {
            let subtitleLabel = UILabel()
            subtitleLabel.text = subtitle
            subtitleLabel.font = .systemFont(ofSize: 14)
            subtitleLabel.textColor = .secondaryLabel
            stack.addArrangedSubview(subtitleLabel)
        }

        // Generate fields dynamically from FormSchema
        for field in viewModel.schema.fields {
            let fieldView = createFieldView(for: field)
            stack.addArrangedSubview(fieldView)
            fieldViews[field.id] = fieldView
        }

        // Submit button
        let submitButton = UIButton(type: .system)
        submitButton.setTitle(viewModel.schema.submitTitle ?? "Submit", for: .normal)
        submitButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        submitButton.addTarget(self, action: #selector(submitTapped), for: .touchUpInside)
        submitButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        stack.addArrangedSubview(submitButton)

        // Layout
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -40),
        ])
    }

    /// Create a labeled text field from a FormField definition.
    private func createFieldView(for field: FormField) -> UIStackView {
        let container = UIStackView()
        container.axis = .vertical
        container.spacing = 4

        // Label
        let label = UILabel()
        label.text = field.title
        label.font = .systemFont(ofSize: 14, weight: .medium)
        container.addArrangedSubview(label)

        // Text field
        let textField = UITextField()
        textField.placeholder = field.placeholder
        textField.borderStyle = .roundedRect
        textField.tag = field.id.hashValue
        textField.heightAnchor.constraint(equalToConstant: 44).isActive = true

        // For amount field, use SecurityKeyboard instead of system keyboard
        if field.id == "amount" {
            textField.inputView = createSecurityKeyboard(for: field)
        }

        // Real-time validation on text change
        let fieldId = field.id
        textField.addTarget(self, action: #selector(fieldChanged(_:)), for: .editingChanged)

        container.addArrangedSubview(textField)

        // Error label (hidden initially)
        let errorLabel = UILabel()
        errorLabel.font = .systemFont(ofSize: 12)
        errorLabel.textColor = .systemRed
        errorLabel.isHidden = true
        errorLabel.tag = fieldId.hashValue &+ 1000  // error label tag
        container.addArrangedSubview(errorLabel)

        return container
    }

    /// Create a SecurityKeyboard for PIN/amount entry.
    private func createSecurityKeyboard(for field: FormField) -> SecurityKeyboardView {
        let kbView = SecurityKeyboardView(field: field)
        self.keyboardView = kbView
        return kbView
    }

    // MARK: - Bindings

    private func setupBindings() {
        viewModel.$validationErrors
            .receive(on: DispatchQueue.main)
            .sink { [weak self] errors in
                self?.updateErrorLabels(errors)
            }
            .store(in: &cancellables)

        viewModel.$submitResult
            .receive(on: DispatchQueue.main)
            .compactMap { $0 }
            .sink { [weak self] message in
                self?.showAlert(message)
            }
            .store(in: &cancellables)
    }

    private func updateErrorLabels(_ errors: [String: String]) {
        for (fieldId, view) in fieldViews {
            guard let stack = view as? UIStackView, stack.arrangedSubviews.count >= 3 else { continue }
            let errorLabel = stack.arrangedSubviews[2] as? UILabel
            if let error = errors[fieldId] {
                errorLabel?.text = error
                errorLabel?.isHidden = false
            } else {
                errorLabel?.isHidden = true
            }
        }
    }

    // MARK: - Actions

    @objc private func fieldChanged(_ textField: UITextField) {
        // Find which field changed based on text field identity
        for (fieldId, view) in fieldViews {
            guard let stack = view as? UIStackView,
                  let fieldTextField = stack.arrangedSubviews[1] as? UITextField,
                  fieldTextField === textField else { continue }
            viewModel.fieldValues[fieldId] = textField.text
            viewModel.validateField(fieldId: fieldId, value: textField.text)
            break
        }
    }

    @objc private func submitTapped() {
        viewModel.submit()
    }

    private func showAlert(_ message: String) {
        let alert = UIAlertController(title: "Success", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
#endif
