// HTTPServerTests.swift
// Tests for HTTP Server

import XCTest
@testable import AgentDebugKit

final class HTTPServerTests: XCTestCase {
    
    // MARK: - HTTPRequest Tests
    
    func testHTTPRequestCreation() {
        let request = HTTPRequest(
            method: "POST",
            path: "/api/test",
            headers: ["Content-Type": "application/json"],
            body: "test body".data(using: .utf8)
        )
        
        XCTAssertEqual(request.method, "POST")
        XCTAssertEqual(request.path, "/api/test")
        XCTAssertEqual(request.headers["Content-Type"], "application/json")
        XCTAssertNotNil(request.body)
    }
    
    // MARK: - HTTPResponse Tests
    
    func testHTTPResponseCreation() {
        let response = HTTPResponse(
            statusCode: 200,
            headers: ["Content-Type": "application/json"],
            body: #"{"result": "success"}"#.data(using: .utf8)
        )
        
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.headers["Content-Type"], "application/json")
        XCTAssertNotNil(response.body)
    }
    
    func testHTTPResponseJSON() {
        struct TestResult: Codable {
            let message: String
            let count: Int
        }
        
        let result = TestResult(message: "hello", count: 42)
        let response = HTTPResponse.json(result)
        
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.headers["Content-Type"], "application/json")
        
        guard let data = response.body,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Failed to parse JSON")
            return
        }
        
        XCTAssertEqual(json["message"] as? String, "hello")
        XCTAssertEqual(json["count"] as? Int, 42)
    }
    
    func testHTTPResponseError() {
        let response = HTTPResponse.error(404, "Not Found")
        
        XCTAssertEqual(response.statusCode, 404)
        XCTAssertEqual(response.headers["Content-Type"], "application/json")
        
        guard let data = response.body,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            XCTFail("Failed to parse JSON")
            return
        }
        
        XCTAssertEqual(json["error"] as? String, "Not Found")
    }
    
    // MARK: - Server Lifecycle Tests
    
    func testServerStartAndStop() throws {
        var handlerCalled = false
        
        let server = HTTPServer(port: 50099) { _ in
            handlerCalled = true
            return HTTPResponse.json(["status": "ok"])
        }
        
        try server.start()
        
        // Give server time to start
        Thread.sleep(forTimeInterval: 0.1)
        
        // Make a request
        let url = URL(string: "http://127.0.0.1:50099/")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = "{}".data(using: .utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let expectation = XCTestExpectation(description: "HTTP request")
        
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            defer { expectation.fulfill() }
            
            guard error == nil else {
                XCTFail("Request failed: \(error!)")
                return
            }
            
            XCTAssertTrue(handlerCalled)
            
            if let httpResponse = response as? HTTPURLResponse {
                XCTAssertEqual(httpResponse.statusCode, 200)
            }
        }
        
        task.resume()
        wait(for: [expectation], timeout: 5.0)
        
        server.stop()
    }
    
    func testServerCORSHeaders() throws {
        let server = HTTPServer(port: 50098) { _ in
            return HTTPResponse.json(["status": "ok"])
        }
        
        try server.start()
        Thread.sleep(forTimeInterval: 0.1)
        
        // Make OPTIONS request
        let url = URL(string: "http://127.0.0.1:50098/")!
        var request = URLRequest(url: url)
        request.httpMethod = "OPTIONS"
        
        let expectation = XCTestExpectation(description: "OPTIONS request")
        
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            defer { expectation.fulfill() }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                XCTFail("No HTTP response")
                return
            }
            
            XCTAssertEqual(httpResponse.statusCode, 204)
            XCTAssertEqual(httpResponse.allHeaderFields["Access-Control-Allow-Origin"] as? String, "*")
        }
        
        task.resume()
        wait(for: [expectation], timeout: 5.0)
        
        server.stop()
    }
}
