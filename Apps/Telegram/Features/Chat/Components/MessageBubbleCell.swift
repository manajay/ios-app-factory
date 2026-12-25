#if canImport(UIKit)
import UIKit

/// Message bubble cell component
///
/// Follows the Cells pattern from Telegram Android.
/// Displays a single message in the chat conversation.
final class MessageBubbleCell: UITableViewCell {
    private let bubbleView = UIView()
    private let messageLabel = UILabel()
    private let timeLabel = UILabel()
    private let senderLabel = UILabel()

    private var leadingConstraint: NSLayoutConstraint!
    private var trailingConstraint: NSLayoutConstraint!

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        messageLabel.text = nil
        timeLabel.text = nil
        senderLabel.text = nil
        senderLabel.isHidden = true
    }

    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        // Bubble
        bubbleView.layer.cornerRadius = 16
        bubbleView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(bubbleView)

        // Sender label (for group chats)
        senderLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        senderLabel.textColor = .white
        senderLabel.isHidden = true
        senderLabel.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.addSubview(senderLabel)

        // Message text
        messageLabel.font = .systemFont(ofSize: 16)
        messageLabel.numberOfLines = 0
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.addSubview(messageLabel)

        // Time
        timeLabel.font = .systemFont(ofSize: 11)
        timeLabel.textColor = .secondaryLabel
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(timeLabel)

        leadingConstraint = bubbleView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16)
        trailingConstraint = bubbleView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)

        NSLayoutConstraint.activate([
            bubbleView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.75),
            bubbleView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),

            senderLabel.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 6),
            senderLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            senderLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -12),

            messageLabel.topAnchor.constraint(equalTo: senderLabel.bottomAnchor, constant: 2),
            messageLabel.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -12),
            messageLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -6),

            timeLabel.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -12),
            timeLabel.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -4),
        ])
    }

    func configure(with message: Message, isCurrentUser: Bool) {
        messageLabel.text = message.text
        timeLabel.text = message.timestamp.formattedAsTime()

        if isCurrentUser {
            // Sent message - right aligned, blue bubble
            bubbleView.backgroundColor = .systemBlue
            messageLabel.textColor = .white
            timeLabel.textColor = .white.withAlphaComponent(0.7)
            senderLabel.isHidden = true

            leadingConstraint.isActive = false
            trailingConstraint.isActive = true
            timeLabel.textColor = .white.withAlphaComponent(0.7)
        } else {
            // Received message - left aligned, gray bubble
            bubbleView.backgroundColor = .systemGray5
            messageLabel.textColor = .label
            timeLabel.textColor = .secondaryLabel
            senderLabel.isHidden = false
            senderLabel.text = message.senderName

            leadingConstraint.isActive = true
            trailingConstraint.isActive = false
        }
    }
}

/// Chat input bar component
///
/// A reusable input bar with a text field and send button.
final class ChatInputBar: UIView {
    private let textField = UITextField()
    private let sendButton = UIButton(type: .system)

    var onSend: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = .systemBackground

        // Separator
        let separator = UIView()
        separator.backgroundColor = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)

        // Text field
        textField.font = .systemFont(ofSize: 16)
        textField.placeholder = "Message"
        textField.borderStyle = .none
        textField.returnKeyType = .send
        textField.delegate = self
        textField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(textField)

        // Text field background
        let textFieldBg = UIView()
        textFieldBg.backgroundColor = .systemGray6
        textFieldBg.layer.cornerRadius = 18
        textFieldBg.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(textFieldBg, belowSubview: textField)

        // Send button
        sendButton.setImage(UIImage(systemName: "arrow.up.circle.fill"), for: .normal)
        sendButton.tintColor = .systemBlue
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sendButton)

        NSLayoutConstraint.activate([
            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5),

            textFieldBg.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            textFieldBg.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            textFieldBg.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            textFieldBg.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            textField.topAnchor.constraint(equalTo: textFieldBg.topAnchor, constant: 6),
            textField.leadingAnchor.constraint(equalTo: textFieldBg.leadingAnchor, constant: 14),
            textField.trailingAnchor.constraint(equalTo: textFieldBg.trailingAnchor, constant: -14),
            textField.bottomAnchor.constraint(equalTo: textFieldBg.bottomAnchor, constant: -6),

            sendButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            sendButton.widthAnchor.constraint(equalToConstant: 32),
            sendButton.heightAnchor.constraint(equalToConstant: 32),
        ])
    }

    @objc private func sendTapped() {
        guard let text = textField.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        onSend?(text)
        textField.text = ""
    }
}

// MARK: - UITextFieldDelegate
extension ChatInputBar: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendTapped()
        return false
    }
}
#endif
