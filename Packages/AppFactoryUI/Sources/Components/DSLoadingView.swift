#if canImport(UIKit)
import UIKit
import DesignSystem

public final class DSLoadingView: UIView {

    public let activityIndicator = UIActivityIndicatorView(style: .medium)
    public let messageLabel = UILabel()

    public var hidesWhenStopped = true

    public init(message: String? = nil) {
        super.init(frame: .zero)
        messageLabel.text = message
        messageLabel.isHidden = message == nil
        setUp()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func startLoading() {
        activityIndicator.startAnimating()
        isHidden = false
    }

    public func stopLoading() {
        activityIndicator.stopAnimating()
        if hidesWhenStopped {
            isHidden = true
        }
    }

    private func setUp() {
        translatesAutoresizingMaskIntoConstraints = false
        isHidden = true

        activityIndicator.color = DS.Color.textSecondary
        activityIndicator.hidesWhenStopped = true

        messageLabel.font = DS.Typography.subheadline
        messageLabel.textColor = DS.Color.textSecondary
        messageLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [activityIndicator, messageLabel])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = DS.Spacing.sm
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
}
#endif
