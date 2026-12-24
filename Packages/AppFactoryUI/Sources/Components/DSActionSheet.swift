#if canImport(UIKit)
import UIKit

/// A bottom action sheet similar to UIAlertController's actionSheet style.
public final class DSActionSheet: UIView {
    public struct Item {
        public let title: String
        public let icon: String? // SF Symbol name
        public let style: Style
        public let handler: (() -> Void)?

        public enum Style { case normal, destructive, cancel }

        public init(title: String, icon: String? = nil, style: Style = .normal, handler: (() -> Void)? = nil) {
            self.title = title
            self.icon = icon
            self.style = style
            self.handler = handler
        }
    }

    private let stackView = UIStackView()
    private let overlayView = UIView()
    private let containerView = UIView()

    public init(title: String? = nil, items: [Item]) {
        super.init(frame: .zero)
        setupUI(title: title, items: items)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI(title: String?, items: [Item]) {
        overlayView.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        overlayView.alpha = 0
        addSubview(overlayView)

        containerView.backgroundColor = .systemBackground
        containerView.layer.cornerRadius = 12
        containerView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        containerView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(containerView)

        stackView.axis = .vertical
        stackView.spacing = 0
        stackView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(stackView)

        if let title = title {
            let titleLabel = UILabel()
            titleLabel.text = title
            titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
            titleLabel.textColor = .secondaryLabel
            titleLabel.textAlignment = .center
            titleLabel.heightAnchor.constraint(equalToConstant: 40).isActive = true
            stackView.addArrangedSubview(titleLabel)
            stackView.addArrangedSubview(separator())
        }

        for item in items {
            if item.style == .cancel {
                stackView.addArrangedSubview(separator(height: 8))
            }
            let button = makeButton(for: item)
            stackView.addArrangedSubview(button)
            stackView.addArrangedSubview(separator())
        }

        NSLayoutConstraint.activate([
            overlayView.topAnchor.constraint(equalTo: topAnchor),
            overlayView.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlayView.bottomAnchor.constraint(equalTo: bottomAnchor),

            containerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stackView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: containerView.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    private func makeButton(for item: Item) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.title = item.title
        config.baseForegroundColor = item.style == .destructive ? .systemRed : .label
        if let icon = item.icon {
            config.image = UIImage(systemName: icon)
            config.imagePlacement = .leading
            config.imagePadding = 12
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20)
        button.configuration = config
        button.addAction(UIAction { [weak self] _ in
            self?.dismiss { item.handler?() }
        }, for: .touchUpInside)
        return button
    }

    private func separator(height: CGFloat = 0.5) -> UIView {
        let sep = UIView()
        sep.backgroundColor = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.heightAnchor.constraint(equalToConstant: height).isActive = true
        return sep
    }

    public func show(in view: UIView, animated: Bool = true) {
        frame = view.bounds
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(self)

        if animated {
            containerView.transform = CGAffineTransform(translationX: 0, y: 300)
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.9, initialSpringVelocity: 0.5) {
                self.overlayView.alpha = 1
                self.containerView.transform = .identity
            }
        } else {
            overlayView.alpha = 1
        }
    }

    public func dismiss(completion: (() -> Void)? = nil) {
        UIView.animate(withDuration: 0.25, animations: {
            self.overlayView.alpha = 0
            self.containerView.transform = CGAffineTransform(translationX: 0, y: 300)
        }) { _ in
            self.removeFromSuperview()
            completion?()
        }
    }
}
#endif
