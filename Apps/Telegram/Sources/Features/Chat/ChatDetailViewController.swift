#if canImport(UIKit)
import UIKit
import ReactiveKit

/// Chat detail screen — message bubbles with incoming/outgoing alignment.
///
/// Demonstrates:
/// - UITableView with self-sizing bubble cells
/// - ReactiveKit binding to messages Property
/// - Compose bar with send button
final class ChatDetailViewController: UIViewController {

    private let viewModel: ChatViewModel
    private var tableView: UITableView!
    private var composeBar: UIView!
    private var textView: UITextView!
    private var sendButton: UIButton!

    init(viewModel: ChatViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupBindings()
    }

    // MARK: - UI

    private func setupUI() {
        title = "Chat"
        view.backgroundColor = .systemBackground

        // Messages table
        tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(MessageBubbleCell.self, forCellReuseIdentifier: "Bubble")
        tableView.separatorStyle = .none
        tableView.allowsSelection = false
        tableView.keyboardDismissMode = .interactive
        view.addSubview(tableView)

        // Compose bar
        composeBar = UIView()
        composeBar.translatesAutoresizingMaskIntoConstraints = false
        composeBar.backgroundColor = .secondarySystemBackground
        view.addSubview(composeBar)

        textView = UITextView()
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.font = .systemFont(ofSize: 16)
        textView.layer.cornerRadius = 8
        textView.layer.borderWidth = 0.5
        textView.layer.borderColor = UIColor.separator.cgColor
        composeBar.addSubview(textView)

        sendButton = UIButton(type: .system)
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.setTitle("Send", for: .normal)
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        composeBar.addSubview(sendButton)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            composeBar.topAnchor.constraint(equalTo: tableView.bottomAnchor),
            composeBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            composeBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            composeBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            textView.topAnchor.constraint(equalTo: composeBar.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: composeBar.leadingAnchor, constant: 12),
            textView.bottomAnchor.constraint(equalTo: composeBar.bottomAnchor, constant: -8),

            sendButton.leadingAnchor.constraint(equalTo: textView.trailingAnchor, constant: 8),
            sendButton.trailingAnchor.constraint(equalTo: composeBar.trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: composeBar.centerYAnchor),
            sendButton.widthAnchor.constraint(equalToConstant: 60)
        ])
    }

    // MARK: - Bindings

    private func setupBindings() {
        viewModel.messages.observeNext { [weak self] _ in
            guard let self else { return }
            self.tableView.reloadData()
            self.scrollToBottom()
        }.dispose(in: _bag)
    }

    private let _bag = DisposeBag()

    private func scrollToBottom() {
        guard !viewModel.messages.value.isEmpty else {            return
        }
        let indexPath = IndexPath(row: viewModel.messages.value.count - 1, section: 0)
        tableView.scrollToRow(at: indexPath, at: .bottom, animated: true)
    }

    @objc private func sendTapped() {
        let text = textView.text ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        viewModel.send(text: text)
        textView.text = ""
    }
}

// MARK: - UITableViewDataSource / UITableViewDelegate

extension ChatDetailViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.messages.value.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Bubble", for: indexPath) as! MessageBubbleCell
        cell.configure(with: viewModel.messages.value[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        60
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }
}

// MARK: - MessageBubbleCell

final class MessageBubbleCell: UITableViewCell {

    private let bubbleView = UIView()
    private let textLabel_ = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        bubbleView.translatesAutoresizingMaskIntoConstraints = false
        bubbleView.layer.cornerRadius = 12
        contentView.addSubview(bubbleView)

        textLabel_.translatesAutoresizingMaskIntoConstraints = false
        textLabel_.numberOfLines = 0
        textLabel_.font = .systemFont(ofSize: 16)
        bubbleView.addSubview(textLabel_)

        NSLayoutConstraint.activate([
            bubbleView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            bubbleView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            bubbleView.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: 0.75),

            textLabel_.topAnchor.constraint(equalTo: bubbleView.topAnchor, constant: 8),
            textLabel_.bottomAnchor.constraint(equalTo: bubbleView.bottomAnchor, constant: -8),
            textLabel_.leadingAnchor.constraint(equalTo: bubbleView.leadingAnchor, constant: 12),
            textLabel_.trailingAnchor.constraint(equalTo: bubbleView.trailingAnchor, constant: -12)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(with message: ChatMessage) {
        textLabel_.text = message.text
        bubbleView.backgroundColor = message.isOutgoing ? .systemBlue : .systemGray5
        textLabel_.textColor = message.isOutgoing ? .white : .label

        bubbleView.constraints.forEach { constraint in
            if constraint.firstAttribute == .leading || constraint.firstAttribute == .trailing {
                constraint.isActive = false
            }
        }
        if message.isOutgoing {
            bubbleView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -12).isActive = true
        } else {
            bubbleView.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 12).isActive = true
        }
    }
}#endif
