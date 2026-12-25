#if canImport(UIKit)
import UIKit
import DI
import ShareKit

/// Profile screen — user profile with share functionality.
///
/// Demonstrates:
/// - ShareKit integration for sharing profile/video content
/// - SharePlatform availability checking
final class ProfileViewController: UIViewController {

    // MARK: - UI

    private var shareButton: UIButton!
    private var platformLabel: UILabel!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    // MARK: - Setup

    private func setupUI() {
        title = "Profile"
        view.backgroundColor = .systemBackground

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 20
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        // Avatar placeholder
        let avatar = UIView()
        avatar.backgroundColor = .systemGray4
        avatar.layer.cornerRadius = 50
        avatar.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        stack.addArrangedSubview(avatar)

        let nameLabel = UILabel()
        nameLabel.text = "Demo User"
        nameLabel.font = .systemFont(ofSize: 20, weight: .bold)
        stack.addArrangedSubview(nameLabel)

        // Platform availability
        platformLabel = UILabel()
        platformLabel.font = .systemFont(ofSize: 12)
        platformLabel.textColor = .secondaryLabel
        platformLabel.textAlignment = .center
        stack.addArrangedSubview(platformLabel)

        // Share button
        shareButton = UIButton(type: .system)
        shareButton.setTitle("Share Profile", for: .normal)
        shareButton.addTarget(self, action: #selector(shareTapped), for: .touchUpInside)
        stack.addArrangedSubview(shareButton)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        updatePlatformLabel()
    }

    private func updatePlatformLabel() {
        guard let shareService = try? AppContext.shared.service(ShareService.self) else { return }
        let platforms = shareService.availablePlatforms()
        let names = platforms.map { "\($0)" }
        platformLabel.text = "Available: \(names.joined(separator: ", "))"
    }

    // MARK: - Actions

    @objc private func shareTapped() {
        guard let shareService = try? AppContext.shared.service(ShareService.self) else { return }

        // Show system share sheet
        let profileURL = URL(string: "https://shortvideo.example.com/user/demo")!
        shareService.shareVideo(url: profileURL, to: .system) { result in
            switch result {
            case .completed:
                print("[ProfileVC] Share completed")
            case .cancelled:
                print("[ProfileVC] Share cancelled")
            case .failed(let reason):
                print("[ProfileVC] Share failed: \(reason)")
            case .notSupported:
                print("[ProfileVC] Platform not supported")
            }
        }
    }
}
#endif
