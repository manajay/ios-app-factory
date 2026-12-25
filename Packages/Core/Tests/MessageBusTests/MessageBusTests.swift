import XCTest
@testable import MessageBus

private struct TestMessage: Message {
    let value: String
}

private struct OtherMessage: Message {
    let number: Int
}

private struct CustomNamedMessage: Message {
    static var name: String { "custom.name" }
    let data: String
}

final class MessageBusTests: XCTestCase {

    // MARK: - Tests

    func testPublishAndSubscribe() async {
        let bus = MessageBus()
        var received: [String] = []

        _ = await bus.subscribe(TestMessage.self) { msg in
            received.append(msg.value)
        }

        await bus.publish(TestMessage(value: "hello"))

        XCTAssertEqual(received, ["hello"])
    }

    func testMultipleSubscribers() async {
        let bus = MessageBus()
        var received1: [String] = []
        var received2: [String] = []

        _ = await bus.subscribe(TestMessage.self) { msg in
            received1.append(msg.value)
        }
        _ = await bus.subscribe(TestMessage.self) { msg in
            received2.append(msg.value)
        }

        await bus.publish(TestMessage(value: "broadcast"))

        XCTAssertEqual(received1, ["broadcast"])
        XCTAssertEqual(received2, ["broadcast"])
    }

    func testDisposableUnsubscribes() async {
        let bus = MessageBus()
        var received: [String] = []

        let disposable = await bus.subscribe(TestMessage.self) { msg in
            received.append(msg.value)
        }

        await bus.publish(TestMessage(value: "first"))
        disposable.dispose()
        // Give the Task in AnonymousDisposable a chance to run
        try? await Task.sleep(nanoseconds: 10_000_000)
        await bus.publish(TestMessage(value: "second"))

        XCTAssertEqual(received, ["first"])
    }

    func testNoHandlerForMessageType() async {
        let bus = MessageBus()
        var received: [String] = []

        _ = await bus.subscribe(TestMessage.self) { msg in
            received.append(msg.value)
        }

        await bus.publish(OtherMessage(number: 42))

        XCTAssertTrue(received.isEmpty)
    }

    func testMessageNameDefault() {
        XCTAssertEqual(TestMessage.name, "TestMessage")
        XCTAssertEqual(OtherMessage.name, "OtherMessage")
    }

    func testCustomMessageName() {
        XCTAssertEqual(CustomNamedMessage.name, "custom.name")
    }
}
