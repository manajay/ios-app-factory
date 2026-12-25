import UIKit

/// Debug panel that provides quick access to debugging tools
public final class DebugPanel {

    public static let shared = DebugPanel()

    private var window: UIWindow?
    private var isVisible = false

    private let tools: [DebugTool]

    private init() {
        self.tools = [
            EnvironmentTool(),
            CacheTool(),
            LogsTool()
        ]
    }

    /// Show the debug panel
    public func show() {
        guard !isVisible else { return }
        isVisible = true

        let panelVC = DebugPanelViewController(tools: tools)
        let navController = UINavigationController(rootViewController: panelVC)

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            window = UIWindow(windowScene: windowScene)
            window?.windowLevel = .alert + 1
            window?.rootViewController = navController
            window?.makeKeyAndVisible()
        }
    }

    /// Hide the debug panel
    public func hide() {
        guard isVisible else { return }
        isVisible = false
        window?.isHidden = true
        window = nil
    }

    /// Toggle debug panel visibility
    public func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }
}

/// Protocol for debug tools that can be added to the debug panel
public protocol DebugTool {
    var name: String { get }
    var icon: String { get }
    func execute()
}

/// Debug panel view controller
private final class DebugPanelViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let tools: [DebugTool]
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    init(tools: [DebugTool]) {
        self.tools = tools
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Debug Panel"
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(doneTapped)
        )

        setupTableView()
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Cell")

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func doneTapped() {
        DebugPanel.shared.hide()
    }

    // MARK: - UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return tools.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Cell", for: indexPath)
        let tool = tools[indexPath.row]

        cell.textLabel?.text = tool.name
        cell.imageView?.image = UIImage(systemName: tool.icon)
        cell.accessoryType = .disclosureIndicator

        return cell
    }

    // MARK: - UITableViewDelegate

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let tool = tools[indexPath.row]
        tool.execute()
    }
}
