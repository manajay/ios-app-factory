#if canImport(UIKit)
import UIKit
import DesignSystem
import MessageBus

/// Settings screen — demonstrates theme switching (A4 / DesignSystem).
///
/// Toggle between light and dark themes; publishes AppEvent.themeChanged
/// on the MessageBus so other screens can react.
final class SettingsViewController: UIViewController {

    private var tableView: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        title = "Settings"
        view.backgroundColor = .systemBackground

        tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "SettingCell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
}

// MARK: - UITableViewDataSource / UITableViewDelegate

extension SettingsViewController: UITableViewDataSource, UITableViewDelegate {

    func numberOfSections(in tableView: UITableView) -> Int { 2 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 2 : 1
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Appearance" : "About"
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SettingCell", for: indexPath)
        if indexPath.section == 0 {
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "Light Theme"
                cell.accessoryType = ThemeManager.shared.preference == .light ? .checkmark : .none
            case 1:
                cell.textLabel?.text = "Dark Theme"
                cell.accessoryType = ThemeManager.shared.preference == .dark ? .checkmark : .none
            default: break
            }
        } else {
            cell.textLabel?.text = "Version 1.0.0"
            cell.selectionStyle = .none
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 0 else { return }
        let preference: ThemePreference = indexPath.row == 0 ? .light : .dark
        ThemeManager.shared.setPreference(preference)
        Task { await MessageBus.shared.publish(AppEvent.themeChanged) }
        tableView.reloadData()
    }
}
#endif