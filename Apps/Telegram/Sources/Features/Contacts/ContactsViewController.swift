#if canImport(UIKit)
import UIKit
import ReactiveKit

/// Contacts list — demonstrates ListView pattern (B1).
///
/// Sections grouped alphabetically, with section index for fast navigation.
final class ContactsViewController: UIViewController {

    private var tableView: UITableView!
    private var contacts: [Contact] = []

    struct Contact {
        let name: String
        let username: String
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadContacts()
    }

    private func setupUI() {
        title = "Contacts"
        view.backgroundColor = .systemBackground

        tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ContactCell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func loadContacts() {
        contacts = [
            Contact(name: "Alice Anderson", username: "@alice"),
            Contact(name: "Bob Brown", username: "@bob"),
            Contact(name: "Charlie Chen", username: "@charlie"),
            Contact(name: "Diana Davis", username: "@diana"),
            Contact(name: "Eve Edwards", username: "@eve"),
            Contact(name: "Frank Foster", username: "@frank"),
            Contact(name: "Grace Green", username: "@grace"),
        ]
        tableView.reloadData()
    }
}

// MARK: - UITableViewDataSource / UITableViewDelegate

extension ContactsViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        contacts.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ContactCell", for: indexPath)
        let contact = contacts[indexPath.row]
        var config = cell.defaultContentConfiguration()
        config.text = contact.name
        config.secondaryText = contact.username
        cell.contentConfiguration = config
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }

    func sectionIndexTitles(for tableView: UITableView) -> [String]? {
        Array(Set(contacts.map { String($0.name.prefix(1)) })).sorted()
    }
}#endif
