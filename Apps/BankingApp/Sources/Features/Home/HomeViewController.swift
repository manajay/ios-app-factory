#if canImport(UIKit)
import UIKit
import Combine
import SecurityKit

/// Home screen — account overview with screenshot protection.
///
/// Demonstrates:
/// - ScreenshotBlocker on sensitive financial data
/// - Combine bindings for account data
/// - Navigation to Transfer feature
final class HomeViewController: UIViewController {

    // MARK: - Properties

    private let viewModel = HomeViewModel()
    private var cancellables = Set<AnyCancellable>()
    private var tableView: UITableView!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()
        viewModel.loadAccounts()

        // Block screenshots — account balances are sensitive
        ScreenshotBlocker.protectView(view)
    }

    // MARK: - UI Setup

    private func setupUI() {
        title = "My Accounts"
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Transfer",
            style: .done,
            target: self,
            action: #selector(transferTapped)
        )

        tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "AccountCell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    // MARK: - Bindings

    private func setupBindings() {
        viewModel.$accounts
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
    }

    // MARK: - Actions

    @objc private func transferTapped() {
        let transferVC = TransferViewController()
        navigationController?.pushViewController(transferVC, animated: true)
    }
}

// MARK: - UITableViewDataSource & Delegate

extension HomeViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return viewModel.accounts.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "AccountCell", for: indexPath)
        let account = viewModel.accounts[indexPath.row]
        cell.textLabel?.text = "\(account.accountName) - \(account.accountNumber)"
        cell.detailTextLabel?.text = String(format: "%.2f", account.balance)
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
#endif
