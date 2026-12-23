#if canImport(UIKit)
import UIKit
import DesignSystem

public final class DSCard: UIView {

    public let contentStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    public init(
        spacing: CGFloat = DS.Spacing.sm,
        insets: NSDirectionalEdgeInsets = NSDirectionalEdgeInsets(
            top: DS.Spacing.md,
            leading: DS.Spacing.md,
            bottom: DS.Spacing.md,
            trailing: DS.Spacing.md
        )
    ) {
        super.init(frame: .zero)
        contentStackView.spacing = spacing
        directionalLayoutMargins = insets
        setUp()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func addContent(_ view: UIView) {
        contentStackView.addArrangedSubview(view)
    }

    private func setUp() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = DS.Color.backgroundSecondary
        layer.cornerRadius = DS.Radius.lg
        layer.cornerCurve = .continuous

        addSubview(contentStackView)
        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(equalTo: layoutMarginsGuide.topAnchor),
            contentStackView.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            contentStackView.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            contentStackView.bottomAnchor.constraint(equalTo: layoutMarginsGuide.bottomAnchor)
        ])
    }
}
#endif
