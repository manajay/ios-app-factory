#if canImport(UIKit)
import UIKit
import DesignSystem

public enum DSToast {

    @MainActor
    public static func show(
        _ message: String,
        in view: UIView,
        duration: TimeInterval = 2.0
    ) {
        view.subviews
            .compactMap { $0 as? DSToastView }
            .forEach { $0.removeFromSuperview() }

        let toast = DSToastView(message: message)
        toast.translatesAutoresizingMaskIntoConstraints = false
        toast.alpha = 0
        view.addSubview(toast)

        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -DS.Spacing.lg
            ),
            toast.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: DS.Spacing.lg),
            toast.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -DS.Spacing.lg),
            toast.widthAnchor.constraint(lessThanOrEqualToConstant: 320)
        ])

        UIView.animate(withDuration: 0.2) {
            toast.alpha = 1
        }

        UIView.animate(
            withDuration: 0.25,
            delay: duration,
            options: [.curveEaseInOut],
            animations: {
                toast.alpha = 0
            },
            completion: { _ in
                toast.removeFromSuperview()
            }
        )
    }
}

private final class DSToastView: UIView {

    private let messageLabel = UILabel()

    init(message: String) {
        super.init(frame: .zero)
        backgroundColor = UIColor.black.withAlphaComponent(0.85)
        layer.cornerRadius = DS.Radius.md
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityLabel = message
        accessibilityTraits = .staticText

        messageLabel.text = message
        messageLabel.font = DS.Typography.callout
        messageLabel.textColor = .white
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(messageLabel)

        NSLayoutConstraint.activate([
            messageLabel.topAnchor.constraint(equalTo: topAnchor, constant: DS.Spacing.sm),
            messageLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: DS.Spacing.md),
            messageLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -DS.Spacing.md),
            messageLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -DS.Spacing.sm)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
#endif
