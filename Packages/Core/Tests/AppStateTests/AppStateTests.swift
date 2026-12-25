import XCTest
@testable import AppState

final class AppStateTests: XCTestCase {

    // MARK: - AppStateStore

    func testInitialState() async {
        let store = AppStateStore(initialState: 0)
        let value = await store.get()
        XCTAssertEqual(value, 0)
    }

    func testUpdateMutatesState() async {
        let store = AppStateStore(initialState: 0)
        await store.update { $0 += 10 }
        let value = await store.get()
        XCTAssertEqual(value, 10)
    }

    func testSetReplacesState() async {
        let store = AppStateStore(initialState: "old")
        await store.set("new")
        let value = await store.get()
        XCTAssertEqual(value, "new")
    }

    func testObserverReceivesUpdates() async throws {
        let store = AppStateStore(initialState: 0)
        let expectation = AsyncStream.makeStream(of: Int.self)

        let token = await store.observe { value in
            expectation.continuation.yield(value)
        }

        await store.update { $0 = 42 }

        var received: [Int] = []
        for await value in expectation.stream {
            received.append(value)
            if received.count == 1 { break }
        }

        XCTAssertEqual(received, [42])
        _ = token // keep alive
    }

    func testMultipleObserversAllReceiveUpdates() async throws {
        let store = AppStateStore(initialState: 0)

        let counter1 = SynchronousCounter()
        let counter2 = SynchronousCounter()

        let token1 = await store.observe { _ in counter1.increment() }
        let token2 = await store.observe { _ in counter2.increment() }

        await store.update { $0 = 5 }

        // Give observers time to be called
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(counter1.count, 1)
        XCTAssertEqual(counter2.count, 1)
        _ = token1
        _ = token2
    }

    func testStructStateWorks() async {
        struct AppState {
            var count: Int = 0
            var name: String = ""
        }

        let store = AppStateStore(initialState: AppState())
        await store.update { $0.count = 5 }
        await store.update { $0.name = "test" }

        let state = await store.get()
        XCTAssertEqual(state.count, 5)
        XCTAssertEqual(state.name, "test")
    }

    // MARK: - AppStateSnapshot

    func testSnapshotCapture() async {
        let snapshotStore = AppStateSnapshotStore<Int>()
        await snapshotStore.capture(42)

        let latest = await snapshotStore.latest()
        XCTAssertEqual(latest?.state, 42)
    }

    func testSnapshotMaxCount() async {
        let snapshotStore = AppStateSnapshotStore<Int>(maxSnapshots: 3)
        for i in 0..<5 {
            await snapshotStore.capture(i)
        }

        let all = await snapshotStore.all()
        XCTAssertEqual(all.count, 3)
        XCTAssertEqual(all.map(\.state), [2, 3, 4])
    }

    func testSnapshotClear() async {
        let snapshotStore = AppStateSnapshotStore<Int>()
        await snapshotStore.capture(1)
        await snapshotStore.capture(2)
        await snapshotStore.clear()

        let all = await snapshotStore.all()
        XCTAssertEqual(all.count, 0)
    }

    // MARK: - Helpers
}

/// Thread-safe counter for test observer callbacks (synchronous, non-actor).
private final class SynchronousCounter: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var count = 0
    func increment() {
        lock.lock()
        defer { lock.unlock() }
        count += 1
    }
}
