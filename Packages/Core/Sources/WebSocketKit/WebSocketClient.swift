import Foundation
import Combine

/// WebSocket client with auto-reconnect and heartbeat support.
///
/// Usage:
/// ```swift
/// let client = WebSocketClient(url: URL(string: "wss://example.com/ws")!)
///
/// // Observe connection state
/// client.statePublisher
///     .sink { print("State: \($0)") }
///     .store(in: &cancellables)
///
/// // Observe messages
/// client.messagePublisher
///     .sink { message in print("Received: \(message)") }
///     .store(in: &cancellables)
///
/// // Connect
/// client.connect()
///
/// // Send messages
/// client.send(.text("Hello"))
/// ```
public final class WebSocketClient: @unchecked Sendable {

    // MARK: - Configuration

    public struct Configuration {
        /// WebSocket URL.
        public let url: URL

        /// URLSession to use for connections.
        public var urlSession: URLSession = .shared

        /// Subprotocols to request.
        public var subprotocols: [String] = []

        /// Additional HTTP headers.
        public var headers: [String: String] = [:]

        /// Heartbeat interval. Set to 0 to disable.
        public var heartbeatInterval: TimeInterval = 30

        /// Heartbeat timeout (how long to wait for pong).
        public var heartbeatTimeout: TimeInterval = 10

        /// Whether to automatically reconnect on disconnect.
        public var autoReconnect: Bool = true

        /// Maximum reconnection attempts. 0 = unlimited.
        public var maxReconnectAttempts: Int = 0

        /// Initial reconnect delay in seconds.
        public var reconnectDelay: TimeInterval = 1.0

        /// Maximum reconnect delay in seconds.
        public var maxReconnectDelay: TimeInterval = 60.0

        /// Reconnect delay multiplier for exponential backoff.
        public var reconnectBackoffMultiplier: Double = 2.0

        /// Connection timeout in seconds.
        public var connectionTimeout: TimeInterval = 30

        public init(url: URL) {
            self.url = url
        }
    }

    // MARK: - Properties

    public let configuration: Configuration

    private let lock = NSLock()
    private let stateSubject: CurrentValueSubject<ConnectionState, Never>
    private let messageSubject = PassthroughSubject<WebSocketMessage, Never>()

    private var task: URLSessionWebSocketTask?
    private var heartbeatTimer: Timer?
    private var heartbeatTimeoutTimer: Timer?
    private var reconnectTimer: Timer?
    private var reconnectAttempt: Int = 0
    private var isIntentionalDisconnect: Bool = false
    private var receiveTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Publishers

    /// Publisher for connection state changes.
    public var statePublisher: AnyPublisher<ConnectionState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    /// Publisher for distinct connection state changes.
    public var distinctStatePublisher: AnyPublisher<ConnectionState, Never> {
        stateSubject.removeDuplicates().eraseToAnyPublisher()
    }

    /// Publisher for incoming messages.
    public var messagePublisher: AnyPublisher<WebSocketMessage, Never> {
        messageSubject.eraseToAnyPublisher()
    }

    /// Current connection state.
    public var state: ConnectionState {
        stateSubject.value
    }

    /// Whether currently connected.
    public var isConnected: Bool {
        state.isConnected
    }

    // MARK: - Initialization

    public init(configuration: Configuration) {
        self.configuration = configuration
        self.stateSubject = CurrentValueSubject(.disconnected(reason: .clientClosed))
    }

    public convenience init(url: URL) {
        self.init(configuration: Configuration(url: url))
    }

    deinit {
        disconnect()
        receiveTask?.cancel()
    }

    // MARK: - Public API

    /// Connect to the WebSocket server.
    public func connect() {
        lock.lock()

        guard !state.isConnected, !state.isConnecting else {
            lock.unlock()
            return
        }

        isIntentionalDisconnect = false
        reconnectAttempt = 0

        lock.unlock()

        establishConnection()
    }

    /// Disconnect from the WebSocket server.
    public func disconnect() {
        lock.lock()
        isIntentionalDisconnect = true
        stopHeartbeat()
        stopReconnectTimer()
        receiveTask?.cancel()
        receiveTask = nil

        let currentTask = task
        task = nil

        stateSubject.send(.disconnected(reason: .clientClosed))
        lock.unlock()

        currentTask?.cancel(with: .normalClosure, reason: nil)
    }

    /// Send a message.
    /// - Parameter message: The message to send.
    /// - Throws: WebSocketError if not connected or send fails.
    public func send(_ message: WebSocketMessage) async throws {
        guard let task = task else {
            throw WebSocketError.notConnected
        }

        do {
            switch message {
            case .text(let text):
                try await task.send(.string(text))
            case .data(let data):
                try await task.send(.data(data))
            case .ping:
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    task.sendPing { error in
                        if let error = error {
                            continuation.resume(throwing: error)
                        } else {
                            continuation.resume()
                        }
                    }
                }
            case .pong:
                // Pong is sent as a text message
                try await task.send(.string("pong"))
            }
        } catch {
            throw WebSocketError.sendFailed(error.localizedDescription)
        }
    }

    /// Send a convertible message.
    public func send<M: WebSocketMessageConvertible>(_ convertible: M) async throws {
        try await send(convertible.toWebSocketMessage())
    }

    // MARK: - Connection

    private func establishConnection() {
        lock.lock()
        stateSubject.send(.connecting)
        lock.unlock()

        var request = URLRequest(url: configuration.url)
        request.timeoutInterval = configuration.connectionTimeout

        for (key, value) in configuration.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let newTask: URLSessionWebSocketTask
        if configuration.subprotocols.isEmpty {
            newTask = configuration.urlSession.webSocketTask(with: configuration.url)
        } else {
            newTask = configuration.urlSession.webSocketTask(
                with: configuration.url,
                protocols: configuration.subprotocols
            )
        }

        lock.lock()
        task = newTask
        lock.unlock()

        newTask.resume()

        // Start receive loop
        startReceiveLoop()

        // Start heartbeat if configured
        if configuration.heartbeatInterval > 0 {
            startHeartbeat()
        }
    }

    private func startReceiveLoop() {
        receiveTask?.cancel()

        receiveTask = Task { [weak self] in
            guard let self = self else { return }

            while !Task.isCancelled {
                guard let task = self.task else { break }

                do {
                    let message = try await task.receive()
                    self.handleReceivedMessage(message)
                } catch {
                    // Check if task was cancelled
                    if Task.isCancelled { break }

                    // Connection lost
                    await MainActor.run {
                        self.handleDisconnect(reason: .lost)
                    }
                    break
                }
            }
        }
    }

    private func handleReceivedMessage(_ message: URLSessionWebSocketTask.Message) {
        let wsMessage: WebSocketMessage

        switch message {
        case .string(let text):
            if text == "ping" {
                wsMessage = .ping
                // Auto-respond to ping
                Task {
                    try? await send(.pong)
                }
            } else if text == "pong" {
                wsMessage = .pong
                handlePong()
            } else {
                wsMessage = .text(text)
            }
        case .data(let data):
            wsMessage = .data(data)
        @unknown default:
            return
        }

        messageSubject.send(wsMessage)
    }

    // MARK: - Heartbeat

    private func startHeartbeat() {
        stopHeartbeat()

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            self.heartbeatTimer = Timer.scheduledTimer(
                withTimeInterval: self.configuration.heartbeatInterval,
                repeats: true
            ) { [weak self] _ in
                self?.sendHeartbeat()
            }
        }
    }

    private func stopHeartbeat() {
        DispatchQueue.main.async { [weak self] in
            self?.heartbeatTimer?.invalidate()
            self?.heartbeatTimer = nil
            self?.heartbeatTimeoutTimer?.invalidate()
            self?.heartbeatTimeoutTimer = nil
        }
    }

    private func sendHeartbeat() {
        Task {
            do {
                try await send(.ping)

                // Start timeout timer
                await MainActor.run { [weak self] in
                    guard let self = self else { return }

                    self.heartbeatTimeoutTimer?.invalidate()
                    self.heartbeatTimeoutTimer = Timer.scheduledTimer(
                        withTimeInterval: self.configuration.heartbeatTimeout,
                        repeats: false
                    ) { [weak self] _ in
                        // Heartbeat timeout - connection lost
                        self?.handleDisconnect(reason: .timeout)
                    }
                }
            } catch {
                // Send failed
                await MainActor.run { [weak self] in
                    self?.handleDisconnect(reason: .lost)
                }
            }
        }
    }

    private func handlePong() {
        // Cancel timeout timer
        DispatchQueue.main.async { [weak self] in
            self?.heartbeatTimeoutTimer?.invalidate()
            self?.heartbeatTimeoutTimer = nil
        }
    }

    // MARK: - Disconnect & Reconnect

    private func handleDisconnect(reason: DisconnectReason) {
        lock.lock()

        stopHeartbeat()
        receiveTask?.cancel()
        receiveTask = nil
        task = nil

        let wasIntentional = isIntentionalDisconnect
        let shouldReconnect = configuration.autoReconnect && !wasIntentional

        if shouldReconnect {
            reconnectAttempt += 1
            stateSubject.send(.reconnecting(attempt: reconnectAttempt))
            lock.unlock()

            scheduleReconnect()
        } else {
            stateSubject.send(.disconnected(reason: reason))
            lock.unlock()
        }
    }

    private func scheduleReconnect() {
        // Calculate delay with exponential backoff
        let delay = calculateReconnectDelay()

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            self.reconnectTimer = Timer.scheduledTimer(
                withTimeInterval: delay,
                repeats: false
            ) { [weak self] _ in
                guard let self = self else { return }

                self.lock.lock()
                let maxAttempts = self.configuration.maxReconnectAttempts
                let currentAttempt = self.reconnectAttempt
                self.lock.unlock()

                if maxAttempts > 0 && currentAttempt > maxAttempts {
                    self.lock.lock()
                    self.stateSubject.send(.disconnected(reason: .lost))
                    self.lock.unlock()
                    return
                }

                self.establishConnection()
            }
        }
    }

    private func calculateReconnectDelay() -> TimeInterval {
        let baseDelay = configuration.reconnectDelay
        let multiplier = configuration.reconnectBackoffMultiplier
        let maxDelay = configuration.maxReconnectDelay

        let delay = baseDelay * pow(multiplier, Double(reconnectAttempt - 1))
        return min(delay, maxDelay)
    }

    private func stopReconnectTimer() {
        DispatchQueue.main.async { [weak self] in
            self?.reconnectTimer?.invalidate()
            self?.reconnectTimer = nil
        }
    }
}
