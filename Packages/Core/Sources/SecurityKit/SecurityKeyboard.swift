#if canImport(UIKit)
import UIKit

/// Randomized security keyboard for entering sensitive data (PINs, passwords).
///
/// Inspired by Chinese banking apps:
/// - Keys are shuffled randomly each time the keyboard appears
/// - Prevents shoulder-surfing and screen recording attacks
/// - Supports number, letter, and mixed layouts
/// - Optional haptic feedback on key press
public final class SecurityKeyboard: UIView {

    // MARK: - Types

    public enum Layout {
        case numbers       // 0-9 + delete
        case letters       // A-Z + delete
        case mixed         // 0-9 + A-Z + delete
    }

    public enum KeyType {
        case character(Character)
        case delete
        case shift
        case done
    }

    // MARK: - Properties

    public var layout: Layout = .numbers
    public var onKeyInput: ((KeyType) -> Void)?
    public var hapticEnabled: Bool = true

    private let rows: [[KeyType]]
    private var keyButtons: [UIButton] = []
    private var isShifted = false

    // MARK: - Init

    public init(layout: Layout = .numbers) {
        self.layout = layout

        switch layout {
        case .numbers:
            self.rows = [
                [.character("1"), .character("2"), .character("3")],
                [.character("4"), .character("5"), .character("6")],
                [.character("7"), .character("8"), .character("9")],
                [.delete, .character("0"), .done]
            ]
        case .letters:
            self.rows = [
                (0..<10).map { .character(Character(String(Character(UnicodeScalar(65 + $0)!)))) },
                (10..<20).map { .character(Character(String(Character(UnicodeScalar(55 + $0)!)))) },
                (20..<26).map { .character(Character(String(Character(UnicodeScalar(45 + $0)!)))) } + [.delete, .shift, .done]
            ]
        case .mixed:
            self.rows = [
                [.character("1"), .character("2"), .character("3"), .character("A"), .character("B"), .character("C")],
                [.character("4"), .character("5"), .character("6"), .character("D"), .character("E"), .character("F")],
                [.character("7"), .character("8"), .character("9"), .character("G"), .character("H"), .character("I")],
                [.delete, .character("0"), .character("J"), .character("K"), .character("L"), .done]
            ]
        }

        super.init(frame: .zero)
        setupUI()
        shuffleKeys()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    // MARK: - Public

    /// Shuffle all keys randomly. Call this each time the keyboard is shown.
    public func shuffleKeys() {
        for button in keyButtons {
            guard let keyType = button.accessibilityValue.flatMap({ _ in button.title(for: .normal) })?.first,
                  keyType != "\u{232B}" && keyType != "\u{21B5}" && keyType != "\u{21E7}" else {
                continue
            }
        }

        // Collect all character keys and shuffle them
        var characters: [Character] = []
        for row in rows {
            for key in row {
                if case .character(let c) = key { characters.append(c) }
            }
        }
        characters.shuffle()

        // Reassign shuffled characters to buttons
        var charIndex = 0
        for button in keyButtons {
            let title = button.title(for: .normal) ?? ""
            if title != "\u{232B}" && title != "\u{21B5}" && title != "\u{21E7}" {
                guard charIndex < characters.count else { break }
                button.setTitle(String(characters[charIndex]), for: .normal)
                charIndex += 1
            }
        }
    }

    // MARK: - UI Setup

    private func setupUI() {
        backgroundColor = UIColor.systemGray6

        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 4
        stackView.distribution = .fillEqually
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])

        for row in rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.spacing = 4
            rowStack.distribution = .fillEqually

            for keyType in row {
                let button = createKeyButton(for: keyType)
                rowStack.addArrangedSubview(button)
                keyButtons.append(button)
            }

            stackView.addArrangedSubview(rowStack)
        }
    }

    private func createKeyButton(for keyType: KeyType) -> UIButton {
        let button = UIButton(type: .system)
        button.titleLabel?.font = .systemFont(ofSize: 22, weight: .medium)
        button.backgroundColor = .white
        button.layer.cornerRadius = 8
        button.setTitleColor(.label, for: .normal)

        switch keyType {
        case .character(let c):
            button.setTitle(String(c), for: .normal)
        case .delete:
            button.setTitle("\u{232B}", for: .normal)
            button.backgroundColor = UIColor.systemGray4
        case .shift:
            button.setTitle("\u{21E7}", for: .normal)
            button.backgroundColor = UIColor.systemGray4
        case .done:
            button.setTitle("\u{21B5}", for: .normal)
            button.backgroundColor = UIColor.systemBlue
            button.setTitleColor(.white, for: .normal)
        }

        button.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)

        // Store key type in accessibility value for identification
        switch keyType {
        case .character: button.accessibilityIdentifier = "char"
        case .delete: button.accessibilityIdentifier = "delete"
        case .shift: button.accessibilityIdentifier = "shift"
        case .done: button.accessibilityIdentifier = "done"
        }

        return button
    }

    @objc private func keyTapped(_ sender: UIButton) {
        if hapticEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        guard let identifier = sender.accessibilityIdentifier else { return }

        switch identifier {
        case "char":
            if let char = sender.title(for: .normal)?.first {
                onKeyInput?(.character(isShifted ? char.uppercased().first! : char))
            }
        case "delete":
            onKeyInput?(.delete)
        case "shift":
            isShifted.toggle()
        case "done":
            onKeyInput?(.done)
        default:
            break
        }
    }

    // MARK: - Intrinsic Size

    public override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 260)
    }
}
#endif
