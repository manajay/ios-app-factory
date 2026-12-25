import XCTest
import Combine
import ReactiveKit
@testable import DI

final class AccountTests: XCTestCase {

    var manager: AccountManager!
    var testDefaults: UserDefaults!
    private var storageKey: String!

    override func setUp() {
        super.setUp()
        storageKey = "AccountManager.test.\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: storageKey)!
        manager = AccountManager(storageKey: storageKey)
        manager.userDefaults = testDefaults
    }

    override func tearDown() {
        // Clean up test UserDefaults
        testDefaults.removePersistentDomain(forName: storageKey)
        manager = nil
        super.tearDown()
    }

    // MARK: - Account Model

    func testAccountCreation() {
        let account = Account(id: "user-1", displayName: "Alice")
        XCTAssertEqual(account.id, "user-1")
        XCTAssertEqual(account.displayName, "Alice")
        XCTAssertNil(account.avatarURL)
        XCTAssertEqual(account.state, .active)
        XCTAssertTrue(account.metadata.isEmpty)
    }

    func testAccountEquatable() {
        let now = Date()
        let a = Account(id: "user-1", displayName: "Alice", lastActiveAt: now, order: 0)
        let b = Account(id: "user-1", displayName: "Alice", lastActiveAt: now, order: 0)
        let c = Account(id: "user-2", displayName: "Bob", lastActiveAt: now, order: 1)

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testAccountCodable() throws {
        let original = Account(
            id: "user-1",
            displayName: "Alice",
            avatarURL: URL(string: "https://example.com/avatar.png"),
            state: .active,
            metadata: ["role": "admin"]
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Account.self, from: data)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.displayName, original.displayName)
        XCTAssertEqual(decoded.avatarURL, original.avatarURL)
        XCTAssertEqual(decoded.state, original.state)
        XCTAssertEqual(decoded.metadata, original.metadata)
    }

    func testAccountStates() {
        XCTAssertEqual(Account.State.active.rawValue, "active")
        XCTAssertEqual(Account.State.loggedOut.rawValue, "loggedOut")
        XCTAssertEqual(Account.State.expired.rawValue, "expired")
    }

    // MARK: - AccountContext

    func testAccountContextCreation() {
        let account = Account(id: "user-1", displayName: "Alice")
        let context = AccountContext(account: account)

        XCTAssertEqual(context.account.id, "user-1")
        XCTAssertFalse(context.isActive)
    }

    func testAccountContextServiceRegistration() throws {
        let account = Account(id: "user-1", displayName: "Alice")
        let context = AccountContext(account: account)

        context.register(String.self) { _ in "Hello from Alice" }

        let resolved = try context.service(String.self)
        XCTAssertEqual(resolved, "Hello from Alice")
    }

    func testAccountContextIsolation() throws {
        let alice = Account(id: "alice", displayName: "Alice")
        let bob = Account(id: "bob", displayName: "Bob")

        let ctxA = AccountContext(account: alice)
        let ctxB = AccountContext(account: bob)

        ctxA.register(String.self) { _ in "Alice's data" }
        ctxB.register(String.self) { _ in "Bob's data" }

        XCTAssertEqual(try ctxA.service(String.self), "Alice's data")
        XCTAssertEqual(try ctxB.service(String.self), "Bob's data")
    }

    func testAccountContextEnvironment() {
        let account = Account(id: "user-1", displayName: "Alice")
        let context = AccountContext(account: account)

        // Account should be pre-populated in environment
        XCTAssertEqual(context.environment[Account.self]?.id, "user-1")

        // Custom values
        context.environment.set(Int.self, 42)
        XCTAssertEqual(context.environment[Int.self], 42)
    }

    func testAccountContextTearDown() throws {
        let account = Account(id: "user-1", displayName: "Alice")
        let context = AccountContext(account: account)
        context.register(String.self) { _ in "test" }
        context.isActive = true

        context.tearDown()

        XCTAssertFalse(context.isActive)
        XCTAssertThrowsError(try context.service(String.self))
    }

    // MARK: - AccountManager

    func testManagerEmpty() {
        XCTAssertTrue(manager.isEmpty)
        XCTAssertEqual(manager.accountCount, 0)
        XCTAssertNil(manager.currentAccount)
        XCTAssertNil(manager.currentContext)
    }

    func testAddAccount() throws {
        let account = Account(id: "user-1", displayName: "Alice")

        let context = try manager.addAccount(account)

        XCTAssertEqual(manager.accountCount, 1)
        XCTAssertEqual(manager.currentAccount?.id, "user-1")
        XCTAssertTrue(context.isActive)
    }

    func testAddMultipleAccounts() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))
        try manager.addAccount(Account(id: "user-2", displayName: "Bob"))

        XCTAssertEqual(manager.accountCount, 2)
        // First added is auto-selected
        XCTAssertEqual(manager.currentAccount?.id, "user-1")
    }

    func testAddDuplicateAccountThrows() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))

        XCTAssertThrowsError(try manager.addAccount(Account(id: "user-1", displayName: "Alice2")))
    }

    func testSwitchAccount() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))
        try manager.addAccount(Account(id: "user-2", displayName: "Bob"))

        try manager.switchTo(id: "user-2")

        XCTAssertEqual(manager.currentAccount?.id, "user-2")
        XCTAssertTrue(manager.context(for: "user-2")!.isActive)
        XCTAssertFalse(manager.context(for: "user-1")!.isActive)
    }

    func testSwitchToNonexistentThrows() {
        XCTAssertThrowsError(try manager.switchTo(id: "nonexistent"))
    }

    func testRemoveAccount() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))
        try manager.addAccount(Account(id: "user-2", displayName: "Bob"))

        try manager.removeAccount(id: "user-1")

        XCTAssertEqual(manager.accountCount, 1)
        // user-1 was active, so user-2 should be auto-selected
        XCTAssertEqual(manager.currentAccount?.id, "user-2")
        XCTAssertNil(manager.context(for: "user-1"))
    }

    func testRemoveActiveAccountSelectsAnother() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))

        try manager.removeAccount(id: "user-1")

        XCTAssertEqual(manager.accountCount, 0)
        XCTAssertNil(manager.currentAccount)
        XCTAssertNil(manager.currentContext)
    }

    func testRemoveNonexistentThrows() {
        XCTAssertThrowsError(try manager.removeAccount(id: "nonexistent"))
    }

    func testUpdateAccount() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))

        try manager.updateAccount(id: "user-1") { account in
            account.displayName = "Alice Updated"
        }

        XCTAssertEqual(manager.currentAccount?.displayName, "Alice Updated")
    }

    func testLogoutAndLogin() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))

        try manager.logout(id: "user-1")
        XCTAssertEqual(manager.currentAccount?.state, .loggedOut)

        try manager.login(id: "user-1")
        XCTAssertEqual(manager.currentAccount?.state, .active)
    }

    // MARK: - Combine Observation

    func testCurrentAccountPublisher() throws {
        var observed: [String?] = []

        let bag = DisposeBag()
        manager.$currentAccount
            .map { $0?.id }
            .sink { observed.append($0) }
            .store(in: bag)

        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))
        try manager.addAccount(Account(id: "user-2", displayName: "Bob"))
        try manager.switchTo(id: "user-2")

        // nil → user-1 (auto-select) → user-1 (unchanged) → user-2
        XCTAssertTrue(observed.contains("user-1"))
        XCTAssertTrue(observed.contains("user-2"))

        bag.cancelAll()
    }

    // MARK: - Context Factory

    func testCustomContextFactory() throws {
        var factoryCalled = false

        manager.contextFactory = { account in
            factoryCalled = true
            let ctx = AccountContext(account: account)
            ctx.register(String.self) { _ in "custom" }
            return ctx
        }

        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))

        XCTAssertTrue(factoryCalled)
        let resolved = try manager.currentContext?.service(String.self)
        XCTAssertEqual(resolved, "custom")
    }

    // MARK: - Persistence

    func testPersistenceSurvivesRecreation() throws {
        try manager.addAccount(Account(id: "user-1", displayName: "Alice"))
        try manager.addAccount(Account(id: "user-2", displayName: "Bob"))

        // Create a new manager with the same storage key — should load persisted data
        let manager2 = AccountManager(storageKey: storageKey)
        manager2.userDefaults = testDefaults

        XCTAssertEqual(manager2.accountCount, 2)
        XCTAssertEqual(manager2.currentAccount?.id, "user-1")
    }
}
