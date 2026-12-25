import Foundation
import Combine

/// Manages multiple user accounts with independent contexts.
///
/// AccountManager is the single source of truth for all accounts.
/// It persists account data, manages switching, and notifies observers.
///
/// Usage:
/// ```swift
/// let manager = AccountManager.shared
///
/// // Add accounts
/// let account = Account(id: "user-1", displayName: "Alice")
/// try manager.addAccount(account)
///
/// // Switch
/// try manager.switchTo("user-2")
///
/// // Observe
/// manager.$currentAccount
///     .sink { account in print("Now: \(account?.displayName ?? "none")") }
///     .store(in: bag)
/// ```
public final class AccountManager: @unchecked Sendable {

    public static let shared = AccountManager()

    // MARK: - Published

    /// All accounts, ordered by last active time (most recent first).
    @Published public private(set) var accounts: [Account] = []

    /// The currently active account (nil if no account).
    @Published public private(set) var currentAccount: Account?

    /// The currently active context (nil if no account).
    @Published public private(set) var currentContext: AccountContext?

    // MARK: - Private

    private var contexts: [String: AccountContext] = [:]
    private let lock = NSLock()
    private let storageKey: String

    /// Factory for creating AccountContexts. Override for custom context setup.
    public var contextFactory: ((Account) -> AccountContext)?

    /// UserDefaults instance for persistence. Override for testing.
    public var userDefaults: UserDefaults = .standard

    // MARK: - Init

    /// Create with a custom storage key (useful for testing).
    public init(storageKey: String = "AccountManager.accounts") {
        self.storageKey = storageKey
        loadAccounts()
    }

    // MARK: - Account Management

    /// Add a new account. Creates a context for it automatically.
    @discardableResult
    public func addAccount(_ account: Account) throws -> AccountContext {
        lock.lock()
        defer { lock.unlock() }

        guard !accounts.contains(where: { $0.id == account.id }) else {
            throw AccountError.duplicateAccount(account.id)
        }

        var newAccount = account
        newAccount.order = accounts.count  // preserve insertion order
        let context = contextFactory?(newAccount) ?? AccountContext(account: newAccount)
        contexts[newAccount.id] = context

        var updated = accounts
        updated.append(newAccount)
        accounts = updated

        // Auto-select if this is the first account
        if accounts.count == 1 {
            selectAccount(newAccount.id, locked: true)
        }

        saveAccounts()
        return context
    }

    /// Remove an account and its context. All data is lost.
    public func removeAccount(id: String) throws {
        lock.lock()
        defer { lock.unlock() }

        guard let index = accounts.firstIndex(where: { $0.id == id }) else {
            throw AccountError.accountNotFound(id)
        }

        // Tear down context
        contexts[id]?.tearDown()
        contexts.removeValue(forKey: id)

        var updated = accounts
        updated.remove(at: index)
        accounts = updated

        // If we removed the active account, select another
        if currentAccount?.id == id {
            if let first = updated.first {
                selectAccount(first.id, locked: true)
            } else {
                currentAccount = nil
                currentContext = nil
            }
        }

        saveAccounts()
    }

    /// Switch to a different account. The previous account's state is preserved.
    public func switchTo(id: String) throws {
        lock.lock()
        defer { lock.unlock() }

        guard accounts.contains(where: { $0.id == id }) else {
            throw AccountError.accountNotFound(id)
        }

        // Deactivate current
        if let currentId = currentAccount?.id {
            contexts[currentId]?.isActive = false
        }

        selectAccount(id, locked: true)
    }

    /// Get the context for a specific account.
    public func context(for id: String) -> AccountContext? {
        lock.lock()
        defer { lock.unlock() }
        return contexts[id]
    }

    /// Number of accounts.
    public var accountCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return accounts.count
    }

    /// Whether there are any accounts.
    public var isEmpty: Bool {
        accounts.isEmpty
    }

    // MARK: - Account State Updates

    /// Update an account's profile (name, avatar, etc).
    public func updateAccount(id: String, update: (inout Account) -> Void) throws {
        lock.lock()
        defer { lock.unlock() }

        guard let index = accounts.firstIndex(where: { $0.id == id }) else {
            throw AccountError.accountNotFound(id)
        }

        var account = accounts[index]
        update(&account)
        account.lastActiveAt = Date()
        accounts[index] = account

        // Update context's account reference
        contexts[id]?.environment.set(Account.self, account)

        // Update current if it's the active account
        if currentAccount?.id == id {
            currentAccount = account
        }

        saveAccounts()
    }

    /// Log out an account (state → loggedOut, context preserved).
    public func logout(id: String) throws {
        try updateAccount(id: id) { account in
            account.state = .loggedOut
        }
    }

    /// Log back in (state → active).
    public func login(id: String) throws {
        try updateAccount(id: id) { account in
            account.state = .active
            account.lastActiveAt = Date()
        }
    }

    // MARK: - Private

    private func selectAccount(_ id: String, locked: Bool) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }

        var account = accounts[index]
        account.lastActiveAt = Date()
        accounts[index] = account

        let context = contexts[id]
        context?.isActive = true

        currentAccount = account
        currentContext = context
    }

    // MARK: - Persistence

    private func saveAccounts() {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadAccounts() {
        guard
            let data = UserDefaults.standard.data(forKey: storageKey),
            let loaded = try? JSONDecoder().decode([Account].self, from: data)
        else { return }

        accounts = loaded.sorted { $0.order < $1.order }

        // Create contexts for loaded accounts
        for account in accounts {
            contexts[account.id] = contextFactory?(account) ?? AccountContext(account: account)
        }

        // Select the most recently active account
        if let first = accounts.first {
            currentAccount = first
            currentContext = contexts[first.id]
            contexts[first.id]?.isActive = true
        }
    }
}

// MARK: - AccountError

public enum AccountError: Error, Equatable {
    case accountNotFound(String)
    case duplicateAccount(String)
}
