import Foundation
import XCTest
@testable import Persistence

final class UserDefaultsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: UserDefaultsStore!

    override func setUpWithError() throws {
        suiteName = "AppFactoryCore-tests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        store = UserDefaultsStore(defaults: defaults)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        store = nil
    }

    func testTypedValuesRoundTripAndRemove() throws {
        store.set("Ada", forKey: "name")
        store.set(Data([0x01, 0x02]), forKey: "blob")
        store.set(true, forKey: "enabled")
        store.set(42, forKey: "count")
        store.set(3.5, forKey: "score")

        XCTAssertEqual(store.string(forKey: "name"), "Ada")
        XCTAssertEqual(store.data(forKey: "blob"), Data([0x01, 0x02]))
        XCTAssertEqual(store.bool(forKey: "enabled"), true)
        XCTAssertEqual(store.integer(forKey: "count"), 42)
        XCTAssertEqual(store.double(forKey: "score"), 3.5)
        XCTAssertTrue(store.contains(key: "name"))

        store.removeValue(forKey: "name")
        XCTAssertNil(store.string(forKey: "name"))
        XCTAssertFalse(store.contains(key: "name"))
    }

    func testRemoveAllClearsStoredValues() {
        store.set("value", forKey: "one")
        store.set(2, forKey: "two")

        store.removeAll()

        XCTAssertNil(store.string(forKey: "one"))
        XCTAssertEqual(store.integer(forKey: "two"), 0)
        XCTAssertFalse(store.contains(key: "two"))
    }
}
