#if canImport(UIKit)
import UIKit
import DesignSystem

public final class DSButton: UIButton {

    public enum Style {
        case primary
        case secondary
        case ghost
        case danger
    }

    public enum Size {
        case small
        case medium
        case large

        var font: UIFont {
            switch self {
            case .small: return DS.Typography.footnote
            case .medium: return DS.Typography.headline
            case .large: return DS.Typography.title3
            }
        }

        var contentInsets: UIEdgeInsets {
            switch self {
            case .small:
                return UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
            case .medium:
                return UIEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
            case .large:
                return UIEdgeInsets(top: 16, left: 24, bottom: 16, right: 24)
            }
        }
    }

    public let style: Style
    public let size: Size

    public init(style: Style = .primary, size: Size = .medium, title: String? = nil) {
        self.style = style
        self.size = size
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        setUp()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var isEnabled: Bool {
        didSet { updateAppearance() }
    }

    public override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateBorderColor()
    }

    private func setUp() {
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = DS.Radius.md
        layer.cornerCurve = .continuous
        titleLabel?.font = size.font
        contentEdgeInsets = size.contentInsets
        updateAppearance()
    }

    private func updateAppearance() {
        titleLabel?.font = size.font
        contentEdgeInsets = size.contentInsets
        setTitleColor(foregroundColor, for: .normal)
        setTitleColor(DS.Color.disabled, for: .disabled)
        backgroundColor = isEnabled ? backgroundColorForStyle : DS.Color.backgroundSecondary
        updateBorderColor()
    }

    private var backgroundColorForStyle: UIColor {
        switch style {
        case .primary: return DS.Color.primary
        case .secondary, .ghost: return .clear
        case .danger: return DS.Color.error
        }
    }

    private var foregroundColor: UIColor {
        switch style {
        case .primary, .danger: return DS.Color.textOnPrimary
        case .secondary, .ghost: return DS.Color.primary
        }
    }

    private func updateBorderColor() {
        guard style == .secondary else {
            layer.borderWidth = 0
            return
        }
        layer.borderWidth = 1
        layer.borderColor = (isEnabled ? DS.Color.primary : DS.Color.disabled).cgColor
    }
}
#endif
