// MCPMessageTests.swift
// Tests for MCP Protocol Message parsing

import XCTest
@testable import AgentDebugKit

final class MCPMessageTests: XCTestCase {
    
    // MARK: - MCPId Tests
    
    func testMCPIdStringDecoding() throws {
        let json = #""abc123""#
        let data = json.data(using: .utf8)!
        let id = try JSONDecoder().decode(MCPId.self, from: data)
        
        if case .string(let value) = id {
            XCTAssertEqual(value, "abc123")
        } else {
            XCTFail("Expected string ID")
        }
    }
    
    func testMCPIdNumberDecoding() throws {
        let json = "42"
        let data = json.data(using: .utf8)!
        let id = try JSONDecoder().decode(MCPId.self, from: data)
        
        if case .number(let value) = id {
            XCTAssertEqual(value, 42)
        } else {
            XCTFail("Expected number ID")
        }
    }
    
    func testMCPIdEncoding() throws {
        let stringId = MCPId.string("test")
        let numberId = MCPId.number(123)
        
        let encoder = JSONEncoder()
        
        let stringData = try encoder.encode(stringId)
        XCTAssertEqual(String(data: stringData, encoding: .utf8), #""test""#)
        
        let numberData = try encoder.encode(numberId)
        XCTAssertEqual(String(data: numberData, encoding: .utf8), "123")
    }
    
    // MARK: - MCPValue Tests
    
    func testMCPValueStringDecoding() throws {
        let json = #""hello""#
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        XCTAssertEqual(value.stringValue, "hello")
    }
    
    func testMCPValueIntDecoding() throws {
        let json = "42"
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        XCTAssertEqual(value.intValue, 42)
    }
    
    func testMCPValueDoubleDecoding() throws {
        let json = "3.14"
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        XCTAssertEqual(value.doubleValue, 3.14, accuracy: 0.001)
    }
    
    func testMCPValueBoolDecoding() throws {
        let trueJson = "true"
        let falseJson = "false"
        
        let trueValue = try JSONDecoder().decode(MCPValue.self, from: trueJson.data(using: .utf8)!)
        let falseValue = try JSONDecoder().decode(MCPValue.self, from: falseJson.data(using: .utf8)!)
        
        XCTAssertEqual(trueValue.boolValue, true)
        XCTAssertEqual(falseValue.boolValue, false)
    }
    
    func testMCPValueNullDecoding() throws {
        let json = "null"
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        if case .null = value {
            // Success
        } else {
            XCTFail("Expected null value")
        }
    }
    
    func testMCPValueDictionaryDecoding() throws {
        let json = #"{"key": "value", "number": 42}"#
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        let dict = value.dictionaryValue
        XCTAssertNotNil(dict)
        XCTAssertEqual(dict?["key"]?.stringValue, "value")
        XCTAssertEqual(dict?["number"]?.intValue, 42)
    }
    
    func testMCPValueArrayDecoding() throws {
        let json = #"[1, 2, 3]"#
        let data = json.data(using: .utf8)!
        let value = try JSONDecoder().decode(MCPValue.self, from: data)
        
        if case .array(let arr) = value {
            XCTAssertEqual(arr.count, 3)
            XCTAssertEqual(arr[0].intValue, 1)
            XCTAssertEqual(arr[1].intValue, 2)
            XCTAssertEqual(arr[2].intValue, 3)
        } else {
            XCTFail("Expected array value")
        }
    }
    
    // MARK: - MCPRequest Tests
    
    func testMCPRequestDecoding() throws {
        let json = """
        {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "tools/list",
            "params": {"key": "value"}
        }
        """
        let data = json.data(using: .utf8)!
        let request = try JSONDecoder().decode(MCPRequest.self, from: data)
        
        XCTAssertEqual(request.jsonrpc, "2.0")
        XCTAssertEqual(request.method, "tools/list")
        
        if case .number(let id) = request.id {
            XCTAssertEqual(id, 1)
        } else {
            XCTFail("Expected number ID")
        }
        
        if case .dictionary(let params) = request.params {
            XCTAssertEqual(params["key"]?.stringValue, "value")
        } else {
            XCTFail("Expected dictionary params")
        }
    }
    
    func testMCPRequestWithoutParams() throws {
        let json = """
        {
            "jsonrpc": "2.0",
            "id": "abc",
            "method": "ping"
        }
        """
        let data = json.data(using: .utf8)!
        let request = try JSONDecoder().decode(MCPRequest.self, from: data)
        
        XCTAssertEqual(request.method, "ping")
        
        if case .string(let id) = request.id {
            XCTAssertEqual(id, "abc")
        } else {
            XCTFail("Expected string ID")
        }
    }
    
    // MARK: - MCPResponse Tests
    
    func testMCPResponseSuccessEncoding() throws {
        let response = MCPResponse(
            id: .number(1),
            result: .value(.string("success"))
        )
        
        let data = try JSONEncoder().encode(response)
        let json = String(data: data, encoding: .utf8)!
        
        XCTAssertTrue(json.contains(#""jsonrpc":"2.0""#))
        XCTAssertTrue(json.contains(#""id":1"#))
        XCTAssertTrue(json.contains(#""result":"success""#))
    }
    
    func testMCPResponseErrorEncoding() throws {
        let response = MCPResponse(
            id: .number(1),
            error: MCPError(code: .methodNotFound, message: "Unknown method")
        )
        
        let data = try JSONEncoder().encode(response)
        let json = String(data: data, encoding: .utf8)!
        
        XCTAssertTrue(json.contains(#""code":-32601"#))
        XCTAssertTrue(json.contains(#""message":"Unknown method""#))
    }
    
    // MARK: - MCPError Tests
    
    func testMCPErrorCodes() {
        XCTAssertEqual(MCPErrorCode.parseError.rawValue, -32700)
        XCTAssertEqual(MCPErrorCode.invalidRequest.rawValue, -32600)
        XCTAssertEqual(MCPErrorCode.methodNotFound.rawValue, -32601)
        XCTAssertEqual(MCPErrorCode.invalidParams.rawValue, -32602)
        XCTAssertEqual(MCPErrorCode.internalError.rawValue, -32603)
        XCTAssertEqual(MCPErrorCode.resourceNotFound.rawValue, -32002)
        XCTAssertEqual(MCPErrorCode.toolNotFound.rawValue, -32003)
        XCTAssertEqual(MCPErrorCode.permissionDenied.rawValue, -32001)
    }
}
