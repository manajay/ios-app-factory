#if canImport(UIKit)
import UIKit

/// Conversation list cell component
///
/// Follows the Cells pattern from Telegram Android:
/// A reusable UI component for displaying conversation items.
final class ConversationCell: UITableViewCell {
    private let avatarView = AvatarView()
    private let titleLabel = UILabel()
    private let lastMessageLabel = UILabel()
    private let timeLabel = UILabel()
    private let unreadBadge = UIView()
    private let unreadCountLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        avatarView.reset()
        titleLabel.text = nil
        lastMessageLabel.text = nil
        timeLabel.text = nil
        unreadBadge.isHidden = true
        unreadCountLabel.text = nil
    }

    private func setupUI() {
        // Avatar
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(avatarView)

        // Title
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        // Last message
        lastMessageLabel.font = .systemFont(ofSize: 15)
        lastMessageLabel.textColor = .secondaryLabel
        lastMessageLabel.lineBreakMode = .byTruncatingTail
        lastMessageLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(lastMessageLabel)

        // Time
        timeLabel.font = .systemFont(ofSize: 13)
        timeLabel.textColor = .tertiaryLabel
        timeLabel.textAlignment = .right
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(timeLabel)

        // Unread badge
        unreadBadge.backgroundColor = .systemBlue
        unreadBadge.layer.cornerRadius = 10
        unreadBadge.isHidden = true
        unreadBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(unreadBadge)

        unreadCountLabel.font = .systemFont(ofSize: 12, weight: .bold)
        unreadCountLabel.textColor = .white
        unreadCountLabel.textAlignment = .center
        unreadCountLabel.translatesAutoresizingMaskIntoConstraints = false
        unreadBadge.addSubview(unreadCountLabel)

        // Layout
        NSLayoutConstraint.activate([
            avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            avatarView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 50),
            avatarView.heightAnchor.constraint(equalToConstant: 50),

            titleLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: timeLabel.leadingAnchor, constant: -8),

            lastMessageLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            lastMessageLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            lastMessageLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),

            timeLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            timeLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            timeLabel.widthAnchor.constraint(equalToConstant: 60),

            unreadBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            unreadBadge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            unreadBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 20),
            unreadBadge.heightAnchor.constraint(equalToConstant: 20),

            unreadCountLabel.centerXAnchor.constraint(equalTo: unreadBadge.centerXAnchor),
            unreadCountLabel.centerYAnchor.constraint(equalTo: unreadBadge.centerYAnchor),
            unreadCountLabel.widthAnchor.constraint(lessThanOrEqualTo: unreadBadge.widthAnchor, constant: -8),
        ])
    }

    func configure(with conversation: Conversation) {
        titleLabel.text = conversation.title
        lastMessageLabel.text = conversation.lastMessage
        timeLabel.text = conversation.lastMessageDate?.formattedAsTime()

        if conversation.unreadCount > 0 {
            unreadBadge.isHidden = false
            unreadCountLabel.text = conversation.unreadCount > 99 ? "99+" : "\(conversation.unreadCount)"
            titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
            lastMessageLabel.font = .systemFont(ofSize: 15, weight: .semibold)
            lastMessageLabel.textColor = .label
        } else {
            unreadBadge.isHidden = true
            titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
            lastMessageLabel.font = .systemFont(ofSize: 15)
            lastMessageLabel.textColor = .secondaryLabel
        }

        avatarView.configure(
            name: conversation.title,
            imageURL: conversation.avatarURL,
            isGroup: conversation.isGroup
        )
    }
}

// MARK: - AvatarView
final class AvatarView: UIView {
    private let imageView = UIImageView()
    private let nameLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        layer.cornerRadius = 25
        clipsToBounds = true
        backgroundColor = .systemGray3

        nameLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        imageView.contentMode = .scaleAspectFill
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        NSLayoutConstraint.activate([
            nameLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    func configure(name: String, imageURL: URL?, isGroup: Bool) {
        if let url = imageURL {
            // In production, use Kingfisher or similar
            nameLabel.text = nil
            imageView.isHidden = false
            nameLabel.isHidden = true
        } else {
            imageView.isHidden = true
            nameLabel.isHidden = false
            let initials = name.split(separator: " ").prefix(2).compactMap { $0.first }.map { String($0) }.joined()
            nameLabel.text = initials.uppercased()
        }

        // Color based on name hash
        let colors: [UIColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemTeal, .systemBlue, .systemPurple, .systemPink]
        let colorIndex = abs(name.hashValue) % colors.count
        backgroundColor = colors[colorIndex]
    }

    func reset() {
        nameLabel.text = nil
        imageView.image = nil
        backgroundColor = .systemGray3
    }
}

// MARK: - Date Extension
extension Date {
    func formattedAsTime() -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: self)
        } else if calendar.isDateInYesterday(self) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MM/dd"
            return formatter.string(from: self)
        }
    }
}
#endif
