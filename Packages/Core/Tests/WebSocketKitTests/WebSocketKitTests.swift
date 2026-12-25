import XCTest
@testable import WebSocketKit

final class ConnectionStateTests: XCTestCase {

    func testInitialState() {
        let state = ConnectionState.disconnected(reason: .clientClosed)
        XCTAssertFalse(state.isConnected)
        XCTAssertFalse(state.isConnecting)
    }

    func testConnectedState() {
        let state = ConnectionState.connected
        XCTAssertTrue(state.isConnected)
        XCTAssertFalse(state.isConnecting)
    }

    func testConnectingState() {
        let state = ConnectionState.connecting
        XCTAssertFalse(state.isConnected)
        XCTAssertTrue(state.isConnecting)
    }

    func testReconnectingState() {
        let state = ConnectionState.reconnecting(attempt: 3)
        XCTAssertFalse(state.isConnected)
        XCTAssertTrue(state.isConnecting)
    }

    func testStateDescription() {
        XCTAssertEqual(ConnectionState.connected.description, "connected")
        XCTAssertEqual(ConnectionState.connecting.description, "connecting")
        XCTAssertEqual(ConnectionState.reconnecting(attempt: 2).description, "reconnecting(attempt: 2)")

        let disconnected = ConnectionState.disconnected(reason: .lost)
        XCTAssertTrue(disconnected.description.contains("disconnected"))
    }
}

// MARK: - DisconnectReason Tests

final class DisconnectReasonTests: XCTestCase {

    func testReasonDescriptions() {
        XCTAssertTrue(DisconnectReason.normal.description.contains("normal"))
        XCTAssertTrue(DisconnectReason.lost.description.contains("lost"))
        XCTAssertTrue(DisconnectReason.clientClosed.description.contains("clientClosed"))
        XCTAssertTrue(DisconnectReason.timeout.description.contains("timeout"))
        XCTAssertTrue(DisconnectReason.serverClosed(code: 1000).description.contains("1000"))
        XCTAssertTrue(DisconnectReason.error("test").description.contains("test"))
    }
}

// MARK: - WebSocketMessage Tests

final class WebSocketMessageTests: XCTestCase {

    func testTextMessage() {
        let message = WebSocketMessage.text("Hello")
        XCTAssertEqual(message.text, "Hello")
        XCTAssertNil(message.data)
        XCTAssertFalse(message.isPing)
        XCTAssertFalse(message.isPong)
    }

    func testDataMessage() {
        let data = Data([0x01, 0x02, 0x03])
        let message = WebSocketMessage.data(data)
        XCTAssertEqual(message.data, data)
        XCTAssertNil(message.text)
    }

    func testPingMessage() {
        let message = WebSocketMessage.ping
        XCTAssertTrue(message.isPing)
        XCTAssertFalse(message.isPong)
    }

    func testPongMessage() {
        let message = WebSocketMessage.pong
        XCTAssertTrue(message.isPong)
        XCTAssertFalse(message.isPing)
    }

    func testStringConvertible() {
        let text = "test message"
        let message = text.toWebSocketMessage()
        XCTAssertEqual(message.text, text)
    }

    func testDataConvertible() {
        let data = Data([0xDE, 0xAD])
        let message = data.toWebSocketMessage()
        XCTAssertEqual(message.data, data)
    }
}

// MARK: - JSONMessage Tests

final class JSONMessageTests: XCTestCase {

    struct TestModel: Codable, Equatable {
        let name: String
        let value: Int
    }

    func testJSONMessage() {
        let model = TestModel(name: "test", value: 42)
        let message = JSONMessage(model)
        let wsMessage = message.toWebSocketMessage()

        XCTAssertNotNil(wsMessage.text)
        XCTAssertTrue(wsMessage.text!.contains("test"))
        XCTAssertTrue(wsMessage.text!.contains("42"))
    }
}

// MARK: - WebSocketClient Tests

final class WebSocketClientTests: XCTestCase {

    func testClientCreation() {
        let url = URL(string: "wss://example.com/ws")!
        let client = WebSocketClient(url: url)

        XCTAssertEqual(client.configuration.url, url)
        XCTAssertFalse(client.isConnected)
        XCTAssertEqual(client.state, .disconnected(reason: .clientClosed))
    }

    func testClientConfiguration() {
        var config = WebSocketClient.Configuration(url: URL(string: "wss://example.com")!)
        config.heartbeatInterval = 10
        config.autoReconnect = false
        config.maxReconnectAttempts = 5
        config.reconnectDelay = 2.0
        config.maxReconnectDelay = 30.0
        config.reconnectBackoffMultiplier = 1.5

        let client = WebSocketClient(configuration: config)

        XCTAssertEqual(client.configuration.heartbeatInterval, 10)
        XCTAssertFalse(client.configuration.autoReconnect)
        XCTAssertEqual(client.configuration.maxReconnectAttempts, 5)
        XCTAssertEqual(client.configuration.reconnectDelay, 2.0)
        XCTAssertEqual(client.configuration.maxReconnectDelay, 30.0)
        XCTAssertEqual(client.configuration.reconnectBackoffMultiplier, 1.5)
    }

    func testInitialState() {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)

        XCTAssertFalse(client.isConnected)
        XCTAssertFalse(client.state.isConnecting)
    }

    func testDisconnect() {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)
        client.disconnect()

        XCTAssertFalse(client.isConnected)
        XCTAssertEqual(client.state, .disconnected(reason: .clientClosed))
    }

    func testSendWhenNotConnected() async {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)

        do {
            try await client.send(.text("test"))
            XCTFail("Should throw error when not connected")
        } catch let error as WebSocketError {
            XCTAssertEqual(error, .notConnected)
        } catch {
            XCTFail("Unexpected error type")
        }
    }

    func testStatePublisher() {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)
        let expectation = expectation(description: "state publisher emits")

        var states: [ConnectionState] = []
        let cancellable = client.statePublisher
            .prefix(1)
            .sink { state in
                states.append(state)
                expectation.fulfill()
            }

        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(states.count, 1)
        cancellable.cancel()
    }

    func testDistinctStatePublisher() {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)
        let expectation = expectation(description: "distinct state publisher emits")

        var states: [ConnectionState] = []
        let cancellable = client.distinctStatePublisher
            .prefix(1)
            .sink { state in
                states.append(state)
                expectation.fulfill()
            }

        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(states.count, 1)
        cancellable.cancel()
    }

    func testMessagePublisher() {
        let client = WebSocketClient(url: URL(string: "wss://example.com")!)

        // Just verify the publisher exists and can be subscribed
        let cancellable = client.messagePublisher
            .sink { _ in }

        // Clean up
        cancellable.cancel()
    }
}

// MARK: - WebSocketError Tests

final class WebSocketErrorTests: XCTestCase {

    func testErrorEquality() {
        XCTAssertEqual(WebSocketError.invalidURL, WebSocketError.invalidURL)
        XCTAssertEqual(WebSocketError.notConnected, WebSocketError.notConnected)
        XCTAssertEqual(WebSocketError.timeout, WebSocketError.timeout)
    }

    func testErrorDescription() {
        let error1 = WebSocketError.connectionFailed("test")
        let error2 = WebSocketError.sendFailed("test")

        // Errors should be distinct
        XCTAssertNotEqual(error1, error2)
    }
}
