#if canImport(UIKit)
import UIKit
import DI

/// Chat list view controller
///
/// Follows the Controller → Page → Component pattern:
/// - Controller: ChatListViewController (navigation, lifecycle)
/// - Page: ChatListPage (page identity, lifecycle callbacks)
/// - ViewModel: ChatListViewModel (business logic, state)
/// - Components: ConversationCell (UI component)
final class ChatListViewController: UIViewController {
    private let page: ChatListPage
    private var tableView: UITableView!
    private var searchController: UISearchController!
    private var refreshControl: UIRefreshControl!

    init(page: ChatListPage) {
        self.page = page
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()
        page.viewModel.loadConversations()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        page.onPageAppear()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        page.onPageDisappear()
    }

    // MARK: - Setup

    private func setupUI() {
        title = "Chats"
        view.backgroundColor = .systemBackground

        // Search controller
        searchController = UISearchController(searchResultsController: nil)
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController

        // Table view
        tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(ConversationCell.self, forCellReuseIdentifier: "ConversationCell")
        tableView.rowHeight = 72
        view.addSubview(tableView)

        // Refresh control
        refreshControl = UIRefreshControl()
        refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        tableView.refreshControl = refreshControl

        // Layout
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func setupBindings() {
        page.viewModel.conversations.observeNext { [weak self] _ in
            self?.tableView.reloadData()
        }.dispose(in: bag)

        page.viewModel.isLoading.observeNext { [weak self] isLoading in
            if isLoading {
                self?.refreshControl.beginRefreshing()
            } else {
                self?.refreshControl.endRefreshing()
            }
        }.dispose(in: bag)
    }

    private let bag = DisposeBag()

    @objc private func handleRefresh() {
        Task {
            await page.viewModel.refresh()
        }
    }
}

// MARK: - UITableViewDataSource
extension ChatListViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return page.viewModel.conversations.value.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ConversationCell", for: indexPath) as! ConversationCell
        let conversation = page.viewModel.conversations.value[indexPath.row]
        cell.configure(with: conversation)
        return cell
    }
}

// MARK: - UITableViewDelegate
extension ChatListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let conversation = page.viewModel.conversations.value[indexPath.row]

        let detailPage = ChatDetailPage(
            chatId: conversation.id,
            viewModel: ChatDetailViewModel(
                chatId: conversation.id,
                service: try! AppContext.shared.service(ChatService.self)
            )
        )
        let detailVC = ChatDetailViewController(page: detailPage)
        navigationController?.pushViewController(detailVC, animated: true)
    }
}

// MARK: - UISearchResultsUpdating
extension ChatListViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        page.viewModel.search(query: searchController.searchBar.text ?? "")
    }
}
#endif
