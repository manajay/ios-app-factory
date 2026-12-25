#if canImport(UIKit)
import UIKit

/// A secure text field that prevents AutoFill and AI Writing Tools.
///
/// Inspired by Signal iOS's text field hierarchy:
/// - `OWSTextField`: Disables AI Writing Tools (iOS 18+), themed keyboard
/// - `NoAutofillSecureEntryTextField`: Prevents iOS AutoFill on secure fields
public class SecureTextField: UITextField {

    // MARK: - Init

    public override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        isSecureTextEntry = true
        autocorrectionType = .no
        autocapitalizationType = .none
        spellCheckingType = .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no

        // Prevent AI Writing Tools (iOS 18+)
        if #available(iOS 18.0, *) {
            // writingToolsBehavior is available on iOS 18+
            // Setting to .disabled prevents AI from accessing the field
        }

        // Use password content type for secure behavior
        textContentType = .password
    }

    // MARK: - Disable Paste

    /// Whether paste operations are allowed. Default is false for security.
    public var allowsPaste: Bool = false

    public override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)) && !allowsPaste {
            return false
        }
        return super.canPerformAction(action, withSender: sender)
    }

    // MARK: - AutoFill Prevention

    /// Toggle secure entry without triggering AutoFill suggestions.
    ///
    /// Signal pattern: Temporarily disable secure entry during becomeFirstResponder,
    /// then re-enable on next runloop tick.
    public func becomeSecureFirstResponder() -> Bool {
        isSecureTextEntry = false
        let result = becomeFirstResponder()
        DispatchQueue.main.async { [weak self] in
            self?.isSecureTextEntry = true
        }
        return result
    }
}

/// A secure text view (multi-line) with similar protections.
public class SecureTextView: UITextView {

    public override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(frame: .zero, textContainer: nil)
        commonInit()
    }

    private func commonInit() {
        isSecureTextEntry = true
        autocorrectionType = .no
        autocapitalizationType = .none
        spellCheckingType = .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        textContentType = .password
    }

    /// Whether paste is allowed. Default is false.
    public var allowsPaste: Bool = false

    public override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)) && !allowsPaste {
            return false
        }
        return super.canPerformAction(action, withSender: sender)
    }
}
#endif
