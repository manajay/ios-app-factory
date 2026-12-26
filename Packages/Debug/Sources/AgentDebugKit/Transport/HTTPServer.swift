// HTTPServer.swift
// Lightweight HTTP Server using Network.framework
// Zero dependencies, iOS 13+

import Foundation
import Network

/// Simple HTTP Server for MCP protocol
public final class HTTPServer {
    
    private let port: UInt16
    private let handler: (HTTPRequest) -> HTTPResponse
    private var listener: NWListener?
    private var connections: Set<Connection> = []
    
    public init(port: UInt16 = 50067, handler: @escaping (HTTPRequest) -> HTTPResponse) {
        self.port = port
        self.handler = handler
    }
    
    public func start() throws {
        let listener = try NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: port)!)
        self.listener = listener
        
        listener.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.log("HTTP Server listening on http://127.0.0.1:\(self?.port ?? 0)")
            case .failed(let error):
                self?.log("Server failed: \(error)")
            default:
                break
            }
        }
        
        listener.newConnectionHandler = { [weak self] connection in
            guard let self = self else { return }
            let conn = Connection(connection: connection, handler: self.handler)
            self.connections.insert(conn)
            conn.start { [weak self] in
                self?.connections.remove(conn)
            }
        }
        
        listener.start(queue: .global(qos: .userInitiated))
    }
    
    public func stop() {
        listener?.cancel()
        listener = nil
        connections.forEach { $0.close() }
        connections.removeAll()
    }
    
    private func log(_ message: String) {
        #if DEBUG
        print("[HTTPServer] \(message)")
        #endif
    }
}

// MARK: - HTTP Request/Response

public struct HTTPRequest {
    public let method: String
    public let path: String
    public let headers: [String: String]
    public let body: Data?
    
    public init(method: String, path: String, headers: [String: String], body: Data?) {
        self.method = method
        self.path = path
        self.headers = headers
        self.body = body
    }
}

public struct HTTPResponse {
    public let statusCode: Int
    public let headers: [String: String]
    public let body: Data?
    
    public init(statusCode: Int = 200, headers: [String: String] = [:], body: Data? = nil) {
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
    }
    
    public static func json(_ value: Encodable) -> HTTPResponse {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(value) else {
            return .error(500, "Failed to encode JSON")
        }
        return HTTPResponse(
            statusCode: 200,
            headers: ["Content-Type": "application/json"],
            body: data
        )
    }
    
    public static func error(_ code: Int, _ message: String) -> HTTPResponse {
        let body = #"{"error":"\#(message)"}"#.data(using: .utf8)
        return HTTPResponse(
            statusCode: code,
            headers: ["Content-Type": "application/json"],
            body: body
        )
    }
}

// MARK: - Connection Handler

private final class Connection: Hashable {
    private let connection: NWConnection
    private let handler: (HTTPRequest) -> HTTPResponse
    private var buffer = Data()
    private var onComplete: (() -> Void)?
    
    init(connection: NWConnection, handler: @escaping (HTTPRequest) -> HTTPResponse) {
        self.connection = connection
        self.handler = handler
    }
    
    func start(onComplete: @escaping () -> Void) {
        self.onComplete = onComplete
        
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.receive()
            case .failed, .cancelled:
                self?.close()
            default:
                break
            }
        }
        
        connection.start(queue: .global(qos: .userInitiated))
    }
    
    func close() {
        connection.cancel()
        onComplete?()
    }
    
    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            
            if let data = data, !data.isEmpty {
                self.buffer.append(data)
                self.processBuffer()
            }
            
            if isComplete || error != nil {
                self.close()
                return
            }
            
            self.receive()
        }
    }
    
    private func processBuffer() {
        // Look for end of headers
        guard let headerEnd = buffer.range(of: "\r\n\r\n".data(using: .utf8)!) else {
            return
        }
        
        let headerData = buffer[buffer.startIndex..<headerEnd.lowerBound]
        guard let headerString = String(data: headerData, encoding: .utf8) else {
            close()
            return
        }
        
        let lines = headerString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            close()
            return
        }
        
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else {
            close()
            return
        }
        
        let method = String(parts[0])
        let path = String(parts[1])
        
        // Parse headers
        var headers: [String: String] = [:]
        var contentLength = 0
        for line in lines.dropFirst() {
            if let colonIndex = line.firstIndex(of: ":") {
                let key = String(line[..<colonIndex]).trimmingCharacters(in: .whitespaces).lowercased()
                let value = String(line[line.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
                headers[key] = value
                if key == "content-length" {
                    contentLength = Int(value) ?? 0
                }
            }
        }
        
        let bodyStart = headerEnd.upperBound
        let bodyEnd = buffer.index(bodyStart, offsetBy: contentLength, limitedBy: buffer.endIndex) ?? buffer.endIndex
        let body = bodyStart < bodyEnd ? Data(buffer[bodyStart..<bodyEnd]) : nil
        
        // Check if we have the full body
        if body?.count ?? 0 < contentLength {
            return  // Wait for more data
        }
        
        // Process request
        let request = HTTPRequest(method: method, path: path, headers: headers, body: body)
        let response = handler(request)
        
        // Send response
        send(response: response)
        
        // Remove processed data from buffer
        buffer.removeSubrange(buffer.startIndex..<bodyEnd)
    }
    
    private func send(response: HTTPResponse) {
        var responseString = "HTTP/1.1 \(response.statusCode) \(statusMessage(for: response.statusCode))\r\n"
        
        var headers = response.headers
        headers["Content-Length"] = "\(response.body?.count ?? 0)"
        headers["Connection"] = "close"
        
        for (key, value) in headers {
            responseString += "\(key): \(value)\r\n"
        }
        responseString += "\r\n"
        
        var data = responseString.data(using: .utf8)!
        if let body = response.body {
            data.append(body)
        }
        
        connection.send(content: data, completion: .contentProcessed { [weak self] _ in
            self?.close()
        })
    }
    
    private func statusMessage(for code: Int) -> String {
        switch code {
        case 200: return "OK"
        case 400: return "Bad Request"
        case 404: return "Not Found"
        case 405: return "Method Not Allowed"
        case 500: return "Internal Server Error"
        default: return "Unknown"
        }
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(connection))
    }
    
    static func == (lhs: Connection, rhs: Connection) -> Bool {
        return ObjectIdentifier(lhs.connection) == ObjectIdentifier(rhs.connection)
    }
}
