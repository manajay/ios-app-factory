import XCTest
@testable import DI

final class WidgetDataTests: XCTestCase {

    // MARK: - WidgetData

    func testWidgetDataCreation() {
        let data = WidgetData(
            lastUpdated: Date(),
            items: [WidgetItem(id: "1", title: "Hello")],
            unreadCount: 3
        )
        XCTAssertEqual(data.items.count, 1)
        XCTAssertEqual(data.unreadCount, 3)
    }

    func testWidgetDataEmpty() {
        let data = WidgetData.empty
        XCTAssertTrue(data.items.isEmpty)
        XCTAssertEqual(data.unreadCount, 0)
        XCTAssertNil(data.tapActionURL)
        XCTAssertTrue(data.metadata.isEmpty)
    }

    func testWidgetDataCodable() throws {
        let original = WidgetData(
            lastUpdated: Date(timeIntervalSince1970: 1000000),
            items: [
                WidgetItem(id: "1", title: "Alice", subtitle: "Hello"),
                WidgetItem(id: "2", title: "Bob", subtitle: "World"),
            ],
            unreadCount: 5,
            tapActionURL: URL(string: "myapp://chat/1"),
            metadata: ["theme": "dark"]
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WidgetData.self, from: data)

        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.items.count, 2)
        XCTAssertEqual(decoded.items[0].title, "Alice")
        XCTAssertEqual(decoded.items[1].title, "Bob")
        XCTAssertEqual(decoded.unreadCount, 5)
        XCTAssertEqual(decoded.tapActionURL?.absoluteString, "myapp://chat/1")
        XCTAssertEqual(decoded.metadata["theme"], "dark")
    }

    func testWidgetDataEquatable() {
        let a = WidgetData(unreadCount: 1)
        let b = WidgetData(unreadCount: 1)
        let c = WidgetData(unreadCount: 2)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testWidgetDataStorageKey() {
        XCTAssertEqual(WidgetData.storageKey, "widget-data")
    }

    // MARK: - WidgetItem

    func testWidgetItemCreation() {
        let item = WidgetItem(
            id: "chat-123",
            title: "Alice",
            subtitle: "Last message",
            imageURL: URL(string: "https://example.com/avatar.png"),
            actionURL: URL(string: "myapp://chat/123")
        )
        XCTAssertEqual(item.id, "chat-123")
        XCTAssertEqual(item.title, "Alice")
        XCTAssertEqual(item.subtitle, "Last message")
        XCTAssertNotNil(item.imageURL)
        XCTAssertNotNil(item.actionURL)
    }

    func testWidgetItemCodable() throws {
        let original = WidgetItem(
            id: "1",
            title: "Test",
            subtitle: "Sub",
            actionURL: URL(string: "myapp://item/1")
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WidgetItem.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testWidgetItemIdentifiable() {
        let items = [
            WidgetItem(id: "a", title: "A"),
            WidgetItem(id: "b", title: "B"),
        ]
        XCTAssertEqual(items[0].id, "a")
        XCTAssertEqual(items[1].id, "b")
    }

    // MARK: - WidgetConfiguration

    func testWidgetConfigurationDefault() {
        let config = WidgetConfiguration.default
        XCTAssertEqual(config.maxItems, 5)
        XCTAssertTrue(config.showsBadge)
        XCTAssertEqual(config.refreshInterval, 900)
        XCTAssertEqual(config.style, .list)
    }

    func testWidgetConfigurationCodable() throws {
        let original = WidgetConfiguration(
            maxItems: 10,
            showsBadge: false,
            refreshInterval: 1800,
            style: .compact
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WidgetConfiguration.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testWidgetConfigurationStyles() {
        XCTAssertEqual(WidgetConfiguration.Style.list.rawValue, "list")
        XCTAssertEqual(WidgetConfiguration.Style.compact.rawValue, "compact")
        XCTAssertEqual(WidgetConfiguration.Style.expanded.rawValue, "expanded")
    }

    func testWidgetConfigurationStorageKey() {
        XCTAssertEqual(WidgetConfiguration.storageKey, "widget-config")
    }

    // MARK: - SharedContainer

    func testSharedContainerProperties() {
        let groupName = "group.test.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: groupName)

        XCTAssertEqual(container.appGroup, groupName)
        // UserDefaults(suiteName:) always creates a suite, even for unknown names
        XCTAssertNotNil(container.userDefaults)
        // isAvailable reflects whether both UserDefaults and directoryURL are present
        // On simulator, directoryURL may be non-nil even without entitlements
        _ = container.isAvailable
    }

    func testSharedContainerSaveAndLoad() throws {
        let suiteName = "test.widget.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: suiteName)
        defer { container.userDefaults?.removePersistentDomain(forName: suiteName) }

        let data = WidgetData(unreadCount: 42, metadata: ["key": "value"])

        XCTAssertNoThrow(try container.save(data, forKey: WidgetData.storageKey))
        let loaded = try container.load(WidgetData.self, forKey: WidgetData.storageKey)
        XCTAssertEqual(loaded.unreadCount, 42)
        XCTAssertEqual(loaded.metadata["key"], "value")
    }

    func testSharedContainerRemove() throws {
        let suiteName = "test.widget.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: suiteName)
        defer { container.userDefaults?.removePersistentDomain(forName: suiteName) }

        let data = WidgetData(unreadCount: 1)
        try container.save(data, forKey: "test-key")
        container.remove(forKey: "test-key")

        XCTAssertThrowsError(try container.load(WidgetData.self, forKey: "test-key"))
    }

    func testSharedContainerLoadMissing() {
        let suiteName = "test.widget.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: suiteName)
        defer { container.userDefaults?.removePersistentDomain(forName: suiteName) }

        XCTAssertThrowsError(try container.load(WidgetData.self, forKey: "nonexistent")) { error in
            XCTAssertEqual(error as? SharedContainerError, .keyNotFound("nonexistent"))
        }
    }

    func testSharedContainerSaveConfig() throws {
        let suiteName = "test.widget.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: suiteName)
        defer { container.userDefaults?.removePersistentDomain(forName: suiteName) }

        let config = WidgetConfiguration(maxItems: 10, style: .compact)
        try container.save(config, forKey: WidgetConfiguration.storageKey)

        let loaded = try container.load(WidgetConfiguration.self, forKey: WidgetConfiguration.storageKey)
        XCTAssertEqual(loaded.maxItems, 10)
        XCTAssertEqual(loaded.style, .compact)
    }

    // MARK: - Integration

    func testFullWidgetDataFlow() throws {
        let suiteName = "test.widget.\(UUID().uuidString)"
        let container = SharedContainer(appGroup: suiteName)
        defer { container.userDefaults?.removePersistentDomain(forName: suiteName) }

        // Main app creates widget data
        let data = WidgetData(
            items: [
                WidgetItem(id: "chat-1", title: "Alice", subtitle: "Hey!"),
                WidgetItem(id: "chat-2", title: "Bob", subtitle: "See you tomorrow"),
            ],
            unreadCount: 7,
            tapActionURL: URL(string: "myapp://chats")
        )

        // Save to shared container
        try container.save(data, forKey: WidgetData.storageKey)
        try container.save(WidgetConfiguration.default, forKey: WidgetConfiguration.storageKey)

        // Widget extension reads it
        let loadedData = try container.load(WidgetData.self, forKey: WidgetData.storageKey)
        let loadedConfig = try container.load(WidgetConfiguration.self, forKey: WidgetConfiguration.storageKey)

        XCTAssertEqual(loadedData.items.count, 2)
        XCTAssertEqual(loadedData.unreadCount, 7)
        XCTAssertEqual(loadedConfig.maxItems, 5)
    }
}
