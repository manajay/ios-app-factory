import UIKit

/// Floating view to display performance metrics
public final class PerformanceMonitorView: UIView {

    private let fpsLabel = UILabel()
    private let memoryLabel = UILabel()
    private let cpuLabel = UILabel()

    private let stackView = UIStackView()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = UIColor.black.withAlphaComponent(0.7)
        layer.cornerRadius = 8
        clipsToBounds = true

        // Setup labels
        fpsLabel.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        fpsLabel.textColor = .green

        memoryLabel.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        memoryLabel.textColor = .yellow

        cpuLabel.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        cpuLabel.textColor = .cyan

        // Setup stack view
        stackView.axis = .vertical
        stackView.spacing = 2
        stackView.alignment = .leading

        stackView.addArrangedSubview(fpsLabel)
        stackView.addArrangedSubview(memoryLabel)
        stackView.addArrangedSubview(cpuLabel)

        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])

        // Add pan gesture for dragging
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(panGesture)

        updateLabels(fps: 0, memory: 0, cpu: 0)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview = superview else { return }

        let translation = gesture.translation(in: superview)
        center = CGPoint(
            x: center.x + translation.x,
            y: center.y + translation.y
        )
        gesture.setTranslation(.zero, in: superview)
    }

    public func updateLabels(fps: Double, memory: Double, cpu: Double) {
        fpsLabel.text = String(format: "FPS: %.1f", fps)
        memoryLabel.text = String(format: "MEM: %.1f MB", memory)
        cpuLabel.text = String(format: "CPU: %.1f%%", cpu)
    }
}

/// Helper to show performance monitor overlay
public extension PerformanceMonitor {

    /// Show performance monitor overlay
    static func showOverlay() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first?.windows
            .first else { return }

        let monitorView = PerformanceMonitorView(frame: CGRect(x: 20, y: 60, width: 140, height: 80))
        window.addSubview(monitorView)

        PerformanceMonitor.shared.delegate = PerformanceMonitorDelegateBridge(view: monitorView)
        PerformanceMonitor.shared.start()
    }

    /// Hide performance monitor overlay
    static func hideOverlay() {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first?.windows
            .first else { return }

        window.subviews
            .compactMap { $0 as? PerformanceMonitorView }
            .forEach { $0.removeFromSuperview() }

        PerformanceMonitor.shared.stop()
        PerformanceMonitor.shared.delegate = nil
    }
}

/// Bridge between PerformanceMonitor and PerformanceMonitorView
private final class PerformanceMonitorDelegateBridge: NSObject, PerformanceMonitorDelegate {

    weak var view: PerformanceMonitorView?

    init(view: PerformanceMonitorView) {
        self.view = view
    }

    func performanceMonitor(_ monitor: PerformanceMonitor, didUpdate metrics: PerformanceMetrics) {
        DispatchQueue.main.async {
            self.view?.updateLabels(fps: metrics.fps, memory: metrics.memory, cpu: metrics.cpu)
        }
    }
}
