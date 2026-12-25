#if canImport(UIKit)
import UIKit
import AVFoundation
import VideoRecorder
import DI

/// Record screen — camera capture with segment recording.
///
/// Demonstrates:
/// - VideoRecorder setup with RecorderConfiguration
/// - Camera preview via previewLayer()
/// - Start/stop/cancel recording controls
/// - Segment management (undo, merge)
final class RecordViewController: UIViewController {

    // MARK: - Properties

    private var recorder: VideoRecorder?
    private var previewLayerView: UIView?
    private var recordButton: UIButton!
    private var cancelButton: UIButton!
    private var switchCameraButton: UIButton!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupRecorder()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Add camera preview to the view hierarchy
        if let previewLayer = recorder?.previewLayer() {
            previewLayer.frame = view.bounds
            previewLayer.videoGravity = .resizeAspectFill
            view.layer.insertSublayer(previewLayer, at: 0)
        }
    }

    // MARK: - Setup

    private func setupRecorder() {
        let outputDir = FileManager.default.temporaryDirectory
        let config = RecorderConfiguration(outputDirectory: outputDir)
        // Configure for short video: high quality, vertical orientation
        let recorder = VideoRecorder(configuration: config)
        self.recorder = recorder

        do {
            try recorder.prepare()
        } catch {
            print("[RecordVC] Failed to prepare recorder: \(error)")
        }
    }

    private func setupUI() {
        view.backgroundColor = .black

        // Record button
        recordButton = UIButton(type: .system)
        recordButton.setTitle("Record", for: .normal)
        recordButton.setTitleColor(.white, for: .normal)
        recordButton.titleLabel?.font = .systemFont(ofSize: 24, weight: .bold)
        recordButton.backgroundColor = .systemRed
        recordButton.layer.cornerRadius = 40
        recordButton.frame = CGRect(x: 0, y: 0, width: 80, height: 80)
        recordButton.addTarget(self, action: #selector(recordTapped), for: .touchUpInside)
        view.addSubview(recordButton)

        // Cancel button
        cancelButton = UIButton(type: .system)
        cancelButton.setTitle("Cancel", for: .normal)
        cancelButton.setTitleColor(.white, for: .normal)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        view.addSubview(cancelButton)

        // Switch camera button
        switchCameraButton = UIButton(type: .system)
        switchCameraButton.setTitle("Switch", for: .normal)
        switchCameraButton.setTitleColor(.white, for: .normal)
        switchCameraButton.addTarget(self, action: #selector(switchCameraTapped), for: .touchUpInside)
        view.addSubview(switchCameraButton)

        // Layout
        recordButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        switchCameraButton.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            recordButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            recordButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -30),

            cancelButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 30),
            cancelButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -45),

            switchCameraButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -30),
            switchCameraButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
        ])
    }

    // MARK: - Actions

    @objc private func recordTapped() {
        guard let recorder = recorder else { return }

        if recorder.isRecording {
            recorder.stopCurrentSegment()
            recordButton.setTitle("Record", for: .normal)

            // After stopping, navigate to edit screen with the merged segments
            navigateToEdit()
        } else {
            do {
                try recorder.startRecording()
                recordButton.setTitle("Stop", for: .normal)
            } catch {
                print("[RecordVC] Failed to start recording: \(error)")
            }
        }
    }

    @objc private func cancelTapped() {
        recorder?.cancelRecording()
        recordButton.setTitle("Record", for: .normal)
    }

    @objc private func switchCameraTapped() {
        try? recorder?.switchCamera()
    }

    // MARK: - Navigation

    private func navigateToEdit() {
        guard let recorder = recorder, !recorder.segments.isEmpty else { return }

        let editVC = EditViewController()
        editVC.segments = recorder.segments.activeSegments
        navigationController?.pushViewController(editVC, animated: true)
    }
}
#endif
