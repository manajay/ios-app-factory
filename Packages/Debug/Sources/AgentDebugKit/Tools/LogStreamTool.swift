// LogStreamTool.swift
// Real-time log streaming via WebSocket

import Foundation
import Network

/// WebSocket server for real-time log streaming
public final class LogStreamServer {
    public static let shared = LogStreamServer()
    
    private var listener: NWListener?
    private var connections: Set<LogStreamConnection> = []
    private let queue = DispatchQueue(label: "com.agentdebugkit.logstream")
    
    public private(set) var isRunning = false
    public var port: UInt16 = 50068
    
    private init() {}
    
    /// Start the WebSocket server
    public func start() {
        guard !isRunning else { return }
        
        do {
            let parameters = NWParameters.tcp
            listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: port)!)
            
            listener?.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    self?.isRunning = true
                    print("🔌 LogStream WebSocket server started on port \(self?.port ?? 0)")
                case .failed(let error):
                    print("❌ LogStream server failed: \(error)")
                    self?.isRunning = false
                default:
                    break
                }
            }
            
            listener?.newConnectionHandler = { [weak self] connection in
                self?.handleNewConnection(connection)
            }
            
            listener?.start(queue: queue)
        } catch {
            print("❌ Failed to start LogStream server: \(error)")
        }
    }
    
    /// Stop the WebSocket server
    public func stop() {
        listener?.cancel()
        listener = nil
        
        for connection in connections {
            connection.close()
        }
        connections.removeAll()
        
        isRunning = false
    }
    
    /// Broadcast a log entry to all connected clients
    public func broadcast(_ logEntry: LogEntry) {
        guard isRunning, !connections.isEmpty else { return }
        
        let message = LogStreamMessage(
            type: "log",
            data: logEntry
        )
        
        if let jsonData = try? JSONEncoder().encode(message),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            for connection in connections {
                connection.send(jsonString)
            }
        }
    }
    
    /// Get connection count
    public var connectionCount: Int {
        return connections.count
    }
    
    private func handleNewConnection(_ nwConnection: NWConnection) {
        let connection = LogStreamConnection(nwConnection: nwConnection)
        connections.insert(connection)
        
        connection.onClose = { [weak self] in
            self?.connections.remove(connection)
        }
        
        connection.start()
        
        // Send welcome message
        let welcome = LogStreamMessage(
            type: "connected",
            data: [
                "message": "Connected to AgentDebugKit LogStream",
                "timestamp": ISO8601DateFormatter().string(from: Date())
            ]
        )
        
        if let jsonData = try? JSONEncoder().encode(welcome),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            connection.send(jsonString)
        }
    }
}

/// WebSocket connection wrapper
private final class LogStreamConnection: Hashable {
    private let nwConnection: NWConnection
    private var receiveBuffer = Data()
    
    var onClose: (() -> Void)?
    
    init(nwConnection: NWConnection) {
        self.nwConnection = nwConnection
    }
    
    func start() {
        nwConnection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.receiveMessage()
            case .failed, .cancelled:
                self?.onClose?()
            default:
                break
            }
        }
        
        nwConnection.start(queue: DispatchQueue(label: "com.agentdebugkit.connection"))
    }
    
    func send(_ message: String) {
        guard let data = message.data(using: .utf8) else { return }
        
        // WebSocket frame (simplified - text frame)
        var frame = Data()
        frame.append(0x81) // FIN + text opcode
        
        if data.count < 126 {
            frame.append(UInt8(data.count))
        } else if data.count < 65536 {
            frame.append(126)
            frame.append(UInt8(data.count >> 8))
            frame.append(UInt8(data.count & 0xFF))
        } else {
            frame.append(127)
            for i in (0..<8).reversed() {
                frame.append(UInt8((data.count >> (i * 8)) & 0xFF))
            }
        }
        
        frame.append(data)
        
        nwConnection.send(content: frame, completion: .contentProcessed { error in
            if let error = error {
                print("❌ Failed to send WebSocket message: \(error)")
            }
        })
    }
    
    func close() {
        nwConnection.cancel()
    }
    
    private func receiveMessage() {
        nwConnection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] content, _, isComplete, error in
            guard let self = self else { return }
            
            if let content = content {
                self.receiveBuffer.append(content)
                self.processReceivedData()
            }
            
            if isComplete || error != nil {
                self.onClose?()
                return
            }
            
            self.receiveMessage()
        }
    }
    
    private func processReceivedData() {
        // Simple message parsing (client messages are typically small)
        // For now, we don't process client messages, just broadcast logs
    }
    
    static func == (lhs: LogStreamConnection, rhs: LogStreamConnection) -> Bool {
        return lhs === rhs
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// WebSocket message structure
private struct LogStreamMessage<T: Encodable>: Encodable {
    let type: String
    let data: T
}

/// MCP Tool: Start log streaming
public final class LogStreamStartTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_stream_start",
            description: "Start real-time log streaming via WebSocket",
            inputSchema: MCPInputSchema(
                properties: [
                    "port": MCPPropertySchema(type: "integer", description: "WebSocket port (default: 50068)")
                ]
            )
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        if let port = arguments?["port"]?.intValue {
            LogStreamServer.shared.port = UInt16(port)
        }
        
        LogStreamServer.shared.start()
        
        let result: [String: MCPValue] = [
            "status": .string("started"),
            "port": .int(Int(LogStreamServer.shared.port)),
            "message": .string("WebSocket server started. Connect to ws://localhost:\(LogStreamServer.shared.port)")
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// MCP Tool: Stop log streaming
public final class LogStreamStopTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_stream_stop",
            description: "Stop real-time log streaming",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        LogStreamServer.shared.stop()
        
        let result: [String: MCPValue] = [
            "status": .string("stopped"),
            "message": .string("WebSocket server stopped")
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

/// MCP Tool: Get log stream status
public final class LogStreamStatusTool: MCPToolHandler {
    
    public var definition: MCPTool {
        MCPTool(
            name: "log_stream_status",
            description: "Get real-time log streaming status",
            inputSchema: MCPInputSchema()
        )
    }
    
    public init() {}
    
    public func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        let result: [String: MCPValue] = [
            "isRunning": .bool(LogStreamServer.shared.isRunning),
            "port": .int(Int(LogStreamServer.shared.port)),
            "connectionCount": .int(LogStreamServer.shared.connectionCount)
        ]
        
        return MCPToolResult(content: [.text(jsonString(result))])
    }
    
    private func jsonString(_ value: [String: MCPValue]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
