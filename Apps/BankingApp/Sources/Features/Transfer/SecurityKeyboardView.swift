#if canImport(UIKit)
import UIKit
import SecurityKit

/// SecurityKeyboard adapter — wraps SecurityKeyboard as a UITextField inputView.
///
/// Demonstrates how SecurityKeyboard integrates with UIKit text fields:
/// - SecurityKeyboard provides randomized key layout (anti-snooping)
/// - Haptic feedback on key press
/// - Shuffles keys periodically for extra security
final class SecurityKeyboardView: UIView {

    private let securityKeyboard: SecurityKeyboard
    private weak var textField: UITextField?
    private let field: FormField

    init(field: FormField) {
        self.field = field
        self.securityKeyboard = SecurityKeyboard(layout: .numbers)
        super.init(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 260))

        setupKeyboard()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Find the text field that uses this as inputView
        if textField == nil, let window = window {
            textField = findTextField(in: window)
        }
        // Shuffle keys for security when keyboard appears
        securityKeyboard.shuffleKeys()
    }

    private func setupKeyboard() {
        securityKeyboard.translatesAutoresizingMaskIntoConstraints = false
        securityKeyboard.hapticEnabled = true
        addSubview(securityKeyboard)

        NSLayoutConstraint.activate([
            securityKeyboard.topAnchor.constraint(equalTo: topAnchor),
            securityKeyboard.leadingAnchor.constraint(equalTo: leadingAnchor),
            securityKeyboard.trailingAnchor.constraint(equalTo: trailingAnchor),
            securityKeyboard.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        // Handle key input
        securityKeyboard.onKeyInput = { [weak self] keyType in
            self?.handleKey(keyType)
        }
    }

    private func handleKey(_ keyType: SecurityKeyboard.KeyType) {
        guard let textField = textField else { return }
        var text = textField.text ?? ""

        switch keyType {
        case .character(let char):
            text.append(char)
            // Apply format pattern (e.g., "#### #### #### ####" for card numbers)
            if let pattern = field.formatPattern {
                text = applyFormatPattern(pattern, to: text)
            }
        case .delete:
            if !text.isEmpty { text.removeLast() }
        case .done:
            textField.resignFirstResponder()
        case .shift:
            break  // Not used for numbers layout
        }

        textField.text = text

        // Trigger value change for validation
        textField.sendActions(for: .editingChanged)
    }

    /// Apply a format pattern to the input (e.g., "#### #### #### ####").
    private func applyFormatPattern(_ pattern: String, to text: String) -> String {
        let digits = text.filter { $0.isNumber }
        var result = ""
        var digitIndex = digits.startIndex

        for char in pattern {
            guard digitIndex < digits.endIndex else { break }
            if char == "#" {
                result.append(digits[digitIndex])
                digitIndex = digits.index(after: digitIndex)
            } else {
                result.append(char)
            }
        }

        return result
    }

    /// Walk the view hierarchy to find the UITextField using this as inputView.
    private func findTextField(in view: UIView) -> UITextField? {
        if let tf = view as? UITextField, tf.inputView === self { return tf }
        for subview in view.subviews {
            if let tf = findTextField(in: subview) { return tf }
        }
        return nil
    }
}
#endif
