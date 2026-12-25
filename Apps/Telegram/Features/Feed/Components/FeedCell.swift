#if canImport(UIKit)
import UIKit
import SwipeKit

/// Feed cell for SwipePageController.
///
/// Implements SwipeContentCell protocol to receive lifecycle callbacks.
/// Each cell displays a full-screen video/image with overlay controls.
final class FeedCell: UIView, SwipeContentCell {
    var contentView: UIView { self }

    private let imageView = UIImageView()
    private let authorLabel = UILabel()
    private let captionLabel = UILabel()
    private let likeButton = UIButton(type: .system)
    private let gradientLayer = CAGradientLayer()

    private var feedItem: FeedItem?
    var onLike: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = .black

        // Background image
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        // Gradient overlay (bottom)
        gradientLayer.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.7).cgColor]
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0.6)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1.0)

        // Author label
        authorLabel.font = .systemFont(ofSize: 17, weight: .bold)
        authorLabel.textColor = .white
        authorLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(authorLabel)

        // Caption label
        captionLabel.font = .systemFont(ofSize: 15)
        captionLabel.textColor = .white
        captionLabel.numberOfLines = 3
        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(captionLabel)

        // Like button
        likeButton.setImage(UIImage(systemName: "heart"), for: .normal)
        likeButton.tintColor = .white
        likeButton.translatesAutoresizingMaskIntoConstraints = false
        likeButton.addTarget(self, action: #selector(likeTapped), for: .touchUpInside)
        addSubview(likeButton)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            authorLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            authorLabel.bottomAnchor.constraint(equalTo: captionLabel.topAnchor, constant: -8),
            authorLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -70),

            captionLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            captionLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -40),
            captionLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -70),

            likeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            likeButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -80),
            likeButton.widthAnchor.constraint(equalToConstant: 44),
            likeButton.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        if gradientLayer.superlayer == nil {
            layer.insertSublayer(gradientLayer, above: imageView.layer)
        }
    }

    // MARK: - SwipeContentCell

    func bindData(_ data: SwipeItemData) {
        guard let item = data.value(forKey: "feedItem") as? FeedItem else { return }
        feedItem = item

        authorLabel.text = "@\(item.author.name)"
        captionLabel.text = item.caption

        updateLikeButton(isLiked: item.isLiked, count: item.likeCount)

        // In production: load image/video from item.mediaURL
        imageView.backgroundColor = .systemGray4 // Placeholder
    }

    func onSwipeIn() {
        // Start playing video if video type
        print("[FeedCell] Swipe in: \(feedItem?.id ?? "unknown")")
        // player.play()
    }

    func onSwipeOut() {
        // Pause video
        print("[FeedCell] Swipe out: \(feedItem?.id ?? "unknown")")
        // player.pause()
    }

    func prepareForReuse() {
        feedItem = nil
        imageView.image = nil
        imageView.backgroundColor = .systemGray4
        authorLabel.text = nil
        captionLabel.text = nil
    }

    // MARK: - Actions

    @objc private func likeTapped() {
        onLike?()
    }

    private func updateLikeButton(isLiked: Bool, count: Int) {
        let imageName = isLiked ? "heart.fill" : "heart"
        likeButton.setImage(UIImage(systemName: imageName), for: .normal)
        likeButton.tintColor = isLiked ? .systemRed : .white
    }
}
#endif
