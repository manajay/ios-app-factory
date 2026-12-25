#if canImport(UIKit)
import UIKit
import ReactiveKit

/// Chat list screen — demonstrates ListView-style diff updates (B1)
/// and ReactiveKit data binding (A1).
///
/// Each row is a Conversation; tapping pushes ChatDetailViewController.
/// A UISearchController filters the list via ChatViewModel.searchQuery.
final class ChatListViewController: UIViewController {

    private let viewModel: ChatViewModel
    private var tableView: UITableView!
    private var searchController: UISearchController!

    init(viewModel: ChatViewModel? = nil) {
        self.viewModel = viewModel ?? (try? AppContext.shared.service(ChatViewModel.self))!
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()
        viewModel.loadConversations()
    }

    // MARK: - UI

    private func setupUI() {
        title = "Chats"
        view.backgroundColor = .systemBackground

        searchController = UISearchController(searchResultsController: nil)
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController

        tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ChatCell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    // MARK: - Bindings (ReactiveKit)

    private func setupBindings() {
        viewModel.conversations.observeNext { [weak self] _ in
            // In production this would perform a diff update via ListView.
            self?.tableView.reloadData()
        }.dispose(in: _bag)
    }

    private let _bag = DisposeBag()
}

// MARK: - UITableViewDataSource / UITableViewDelegate

extension ChatListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.filteredConversations.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChatCell", for: indexPath)
        let conv = viewModel.filteredConversations[indexPath.row]
        var config = cell.defaultContentConfiguration()
        config.text = conv.name
        config.secondaryText = conv.lastMessage
        cell.contentConfiguration = config
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let conv = viewModel.filteredConversations[indexPath.row]
        viewModel.openConversation(conv.id)
        let detail = ChatDetailViewController(viewModel: viewModel)
        navigationController?.pushViewController(detail, animated: true)
    }
}

// MARK: - UISearchResultsUpdating

extension ChatListViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        viewModel.searchQuery.value = searchController.searchBar.text ?? ""
    }
}#endif
