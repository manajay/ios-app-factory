#if canImport(UIKit)
import UIKit

/// A configurable alert dialog with title, message, and action buttons.
public final class DSDialog: UIView {
    public struct Action {
        public let title: String
        public let style: Style
        public let handler: (() -> Void)?

        public enum Style { case normal, destructive, cancel }

        public init(title: String, style: Style = .normal, handler: (() -> Void)? = nil) {
            self.title = title
            self.style = style
            self.handler = handler
        }
    }

    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let stackView = UIStackView()
    private let containerView = UIView()
    private let overlayView = UIView()

    public init(title: String, message: String, actions: [Action]) {
        super.init(frame: .zero)
        setupUI(title: title, message: message, actions: actions)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI(title: String, message: String, actions: [Action]) {
        // Overlay
        overlayView.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        overlayView.alpha = 0
        addSubview(overlayView)

        // Container
        containerView.backgroundColor = .systemBackground
        containerView.layer.cornerRadius = 16
        containerView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(containerView)

        // Title
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        // Message
        messageLabel.text = message
        messageLabel.font = .systemFont(ofSize: 15)
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.translatesAutoresizingMaskIntoConstraints = false

        // Button stack
        stackView.axis = .horizontal
        stackView.spacing = 12
        stackView.distribution = .fillEqually
        stackView.translatesAutoresizingMaskIntoConstraints = false

        for action in actions {
            let button = UIButton(type: .system)
            button.setTitle(action.title, for: .normal)
            button.tag = actions.firstIndex(where: { $0.title == action.title }) ?? 0
            button.addAction(UIAction { [weak self] _ in
                self?.dismiss {
                    action.handler?()
                }
            }, for: .touchUpInside)
            switch action.style {
            case .destructive: button.setTitleColor(.systemRed, for: .normal)
            case .cancel: button.setTitleColor(.secondaryLabel, for: .normal)
            case .normal: break
            }
            stackView.addArrangedSubview(button)
        }

        // Layout
        let innerStack = UIStackView(arrangedSubviews: [titleLabel, messageLabel, stackView])
        innerStack.axis = .vertical
        innerStack.spacing = 16
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(innerStack)

        NSLayoutConstraint.activate([
            overlayView.topAnchor.constraint(equalTo: topAnchor),
            overlayView.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlayView.bottomAnchor.constraint(equalTo: bottomAnchor),

            containerView.centerXAnchor.constraint(equalTo: centerXAnchor),
            containerView.centerYAnchor.constraint(equalTo: centerYAnchor),
            containerView.widthAnchor.constraint(lessThanOrEqualToConstant: 300),

            innerStack.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 24),
            innerStack.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            innerStack.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),
            innerStack.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -24),

            stackView.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    public func show(in view: UIView, animated: Bool = true) {
        frame = view.bounds
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(self)

        if animated {
            containerView.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
            UIView.animate(withDuration: 0.25) {
                self.overlayView.alpha = 1
                self.containerView.transform = .identity
            }
        } else {
            overlayView.alpha = 1
        }
    }

    public func dismiss(completion: (() -> Void)? = nil) {
        UIView.animate(withDuration: 0.2, animations: {
            self.overlayView.alpha = 0
            self.containerView.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        }) { _ in
            self.removeFromSuperview()
            completion?()
        }
    }
}
#endif
