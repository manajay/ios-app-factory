#if canImport(UIKit)
import UIKit

/// Prevents screenshots and screen recording of specific views.
///
/// Inspired by Signal iOS's `ScreenshotBlocking`:
/// On iOS 27+, exploits UITextField.isSecureTextEntry's internal content redaction
/// to mark arbitrary views as screenshot-proof.
///
/// On earlier iOS versions, uses a secure text field overlay technique.
public enum ScreenshotBlocker {

    // MARK: - iOS 27+ UITextField Hack

    /// Enable or disable screenshot blocking on a view.
    ///
    /// Signal's technique:
    /// 1. Create a UITextField (which has internal content redaction for secure fields)
    /// 2. Find its internal TextLayoutCanvasView subview
    /// 3. Swap in the target view's layer
    /// 4. Toggle isSecureTextEntry to apply the redaction flag
    /// 5. Restore the original layer
    @available(iOS 27.0, *)
    public static func setBlocksScreenshots(_ blocks: Bool, on view: UIView) {
        let textField = UITextField()
        textField.frame = view.bounds

        // Find the internal canvas view
        guard let canvasView = findCanvasView(in: textField) else { return }
        let canvasLayer = canvasView.layer

        // Swap in the target view's layer
        canvasView.setValue(view.layer, forKey: "layer")

        // Toggle secure entry to trigger redaction flag on the layer
        textField.isSecureTextEntry = !blocks
        textField.isSecureTextEntry = blocks

        // Restore original layer
        canvasView.setValue(canvasLayer, forKey: "layer")
    }

    /// Find the internal TextLayoutCanvasView in a UITextField.
    @available(iOS 27.0, *)
    private static func findCanvasView(in textField: UITextField) -> UIView? {
        // The internal class name may vary by iOS version
        for subview in textField.subviews {
            let className = String(describing: type(of: subview))
            if className.contains("Canvas") || className.contains("TextLayout") {
                return subview
            }
        }
        return textField.subviews.first
    }

    // MARK: - Pre-iOS 27 Fallback: Secure Text Field Overlay

    /// Create an overlay view that hides content in screenshots and screen recordings.
    ///
    /// This technique uses a UITextField with isSecureTextEntry as a background layer.
    /// Works on all iOS versions but only prevents content from appearing in
    /// screenshots/recordings — the actual view remains visible on screen.
    public static func createSecureOverlay(for view: UIView) -> UIView {
        let overlay = SecureOverlayView()
        overlay.frame = view.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return overlay
    }

    /// Apply screen protection to a view controller's view.
    ///
    /// Adds a secure overlay that prevents content from being captured
    /// in screenshots and screen recordings.
    public static func protectView(_ view: UIView) {
        if #available(iOS 27.0, *) {
            setBlocksScreenshots(true, on: view)
        } else {
            let overlay = createSecureOverlay(for: view)
            view.addSubview(overlay)
        }
    }
}

// MARK: - SecureOverlayView

/// A view that uses UITextField's secure entry to prevent screenshot capture.
private class SecureOverlayView: UIView {
    private let secureField = UITextField()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupSecureField()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupSecureField()
    }

    private func setupSecureField() {
        secureField.isSecureTextEntry = true
        secureField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(secureField)

        NSLayoutConstraint.activate([
            secureField.topAnchor.constraint(equalTo: topAnchor),
            secureField.leadingAnchor.constraint(equalTo: leadingAnchor),
            secureField.trailingAnchor.constraint(equalTo: trailingAnchor),
            secureField.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Secure field needs to be first responder for protection to work
        secureField.becomeFirstResponder()
    }
}
#endif
