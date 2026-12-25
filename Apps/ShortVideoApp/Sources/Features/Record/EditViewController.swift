#if canImport(UIKit)
import UIKit
import CoreImage
import BeautyFilter
import VideoRecorder

/// Edit screen — beauty filter preview and adjustment.
///
/// Demonstrates:
/// - BeautyFilterProcessor for real-time preview
/// - FilterPreset for one-tap beauty effects
/// - Individual filter adjustments (brightness, smoothing, etc.)
final class EditViewController: UIViewController {

    // MARK: - Properties

    var segments: [VideoSegment] = []

    private let processor = BeautyFilterProcessor()
    private var previewImageView: UIImageView!
    private var currentImage: CIImage?

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadPreviewFrame()
    }

    // MARK: - Setup

    private func setupUI() {
        title = "Edit"
        view.backgroundColor = .black

        // Preview image
        previewImageView = UIImageView(frame: .zero)
        previewImageView.contentMode = .scaleAspectFit
        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewImageView)

        // Filter preset buttons
        let presetStack = UIStackView()
        presetStack.axis = .horizontal
        presetStack.spacing = 12
        presetStack.distribution = .fillEqually
        presetStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(presetStack)

        for preset in FilterPreset.allCases {
            let button = UIButton(type: .system)
            button.setTitle(preset.displayName, for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            button.backgroundColor = .darkGray
            button.layer.cornerRadius = 8
            button.addTarget(self, action: #selector(presetTapped(_:)), for: .touchUpInside)
            button.tag = FilterPreset.allCases.firstIndex(of: preset) ?? 0
            presetStack.addArrangedSubview(button)
        }

        // Adjust buttons (individual filters)
        let adjustStack = UIStackView()
        adjustStack.axis = .horizontal
        adjustStack.spacing = 8
        adjustStack.distribution = .fillEqually
        adjustStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(adjustStack)

        let adjustTypes: [BeautyFilterType] = [.brightness, .contrast, .smoothing, .whitening, .saturation]
        for filterType in adjustTypes {
            let button = UIButton(type: .system)
            button.setTitle(filterType.displayName, for: .normal)
            button.setTitleColor(.lightGray, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 12)
            button.addTarget(self, action: #selector(adjustTapped(_:)), for: .touchUpInside)
            button.tag = filterType.hashValue
            adjustStack.addArrangedSubview(button)
        }

        NSLayoutConstraint.activate([
            previewImageView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            previewImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewImageView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.5),

            presetStack.topAnchor.constraint(equalTo: previewImageView.bottomAnchor, constant: 20),
            presetStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            presetStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            presetStack.heightAnchor.constraint(equalToConstant: 44),

            adjustStack.topAnchor.constraint(equalTo: presetStack.bottomAnchor, constant: 12),
            adjustStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            adjustStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            adjustStack.heightAnchor.constraint(equalToConstant: 36),
        ])
    }

    // MARK: - Preview

    private func loadPreviewFrame() {
        // Load a frame from the first segment for preview
        // In production: extract a frame using AVAssetImageGenerator
        // For demo: create a placeholder CIImage
        let ciImage = CIImage(color: CIColor(red: 0.8, green: 0.6, blue: 0.5))
            .cropped(to: CGRect(x: 0, y: 0, width: 375, height: 500))
        currentImage = ciImage
        updatePreview()
    }

    private func updatePreview() {
        guard let image = currentImage,
              let cgImage = processor.render(image) else { return }
        previewImageView.image = UIImage(cgImage: cgImage)
    }

    // MARK: - Actions

    @objc private func presetTapped(_ sender: UIButton) {
        let presets = FilterPreset.allCases
        guard sender.tag < presets.count, let image = currentImage else { return }
        let preset = presets[sender.tag]

        if let filtered = processor.applyPreset(preset, to: image) {
            currentImage = filtered
            updatePreview()
        }
    }

    @objc private func adjustTapped(_ sender: UIButton) {
        // Cycle through intensity levels for demo
        let types = [BeautyFilterType.brightness, .contrast, .smoothing, .whitening, .saturation]
        guard let type = types.first(where: { $0.hashValue == sender.tag }),
              let image = currentImage else { return }

        let intensity = type.defaultIntensity
        if let filtered = processor.apply(type, intensity: intensity, to: image) {
            currentImage = filtered
            updatePreview()
        }
    }
}
#endif
