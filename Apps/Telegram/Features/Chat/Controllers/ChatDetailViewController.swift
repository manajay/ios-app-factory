#if canImport(UIKit)
import UIKit
import DI
import ReactiveKit

/// Chat detail view controller
///
/// Follows the Controller → Page → Component pattern:
/// - Controller: ChatDetailViewController (navigation, lifecycle)
/// - Page: ChatDetailPage (page identity, lifecycle callbacks)
/// - ViewModel: ChatDetailViewModel (business logic, state)
/// - Components: MessageBubbleCell, InputBar (UI components)
final class ChatDetailViewController: UIViewController {
    private let page: ChatDetailPage
    private var tableView: UITableView!
    private var inputBar: ChatInputBar!
    private var inputBarBottomConstraint: NSLayoutConstraint!

    init(page: ChatDetailPage) {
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
        page.viewModel.loadMessages()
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
        view.backgroundColor = .systemBackground
        navigationItem.title = page.chatId // In production, load conversation title

        // Table view for messages
        tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(MessageBubbleCell.self, forCellReuseIdentifier: "MessageBubbleCell")
        tableView.separatorStyle = .none
        tableView.keyboardDismissMode = .interactive
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        view.addSubview(tableView)

        // Input bar
        inputBar = ChatInputBar()
        inputBar.translatesAutoresizingMaskIntoConstraints = false
        inputBar.onSend = { [weak self] text in
            self?.page.viewModel.inputText.value = text
            self?.page.viewModel.sendMessage()
        }
        view.addSubview(inputBar)

        inputBarBottomConstraint = inputBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: inputBar.topAnchor),

            inputBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            inputBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            inputBarBottomConstraint,
            inputBar.heightAnchor.constraint(equalToConstant: 56)
        ])

        // Keyboard handling
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillShow(_:)),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    private func setupBindings() {
        page.viewModel.messages.observeNext { [weak self] _ in
            self?.tableView.reloadData()
            self?.scrollToBottom()
        }.dispose(in: bag)

        page.viewModel.isLoading.observeNext { [weak self] isLoading in
            if isLoading {
                self?.navigationItem.rightBarButtonItem = nil // Could show spinner
            }
        }.dispose(in: bag)
    }

    private let bag = DisposeBag()

    private func scrollToBottom() {
        guard !page.viewModel.messages.value.isEmpty else { return }
        let lastRow = page.viewModel.messages.value.count - 1
        let indexPath = IndexPath(row: lastRow, section: 0)
        tableView.scrollToRow(at: indexPath, at: .bottom, animated: true)
    }

    // MARK: - Keyboard

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        inputBarBottomConstraint.constant = -frame.height + view.safeAreaInsets.bottom
        UIView.animate(withDuration: 0.3) { self.view.layoutIfNeeded() }
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        inputBarBottomConstraint.constant = 0
        UIView.animate(withDuration: 0.3) { self.view.layoutIfNeeded() }
    }
}

// MARK: - UITableViewDataSource
extension ChatDetailViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return page.viewModel.messages.value.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "MessageBubbleCell", for: indexPath) as! MessageBubbleCell
        let message = page.viewModel.messages.value[indexPath.row]
        let isCurrentUser = message.senderId == "current_user"
        cell.configure(with: message, isCurrentUser: isCurrentUser)
        return cell
    }
}

// MARK: - UITableViewDelegate
extension ChatDetailViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
#endif
