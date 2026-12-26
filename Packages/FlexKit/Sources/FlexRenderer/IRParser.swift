import Foundation

/// Errors that can occur during IR parsing.
public enum IRParserError: Error, LocalizedError, Sendable {
    case invalidJSON(String)
    case decodingFailed(String)
    case unsupportedVersion(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let detail): return "Invalid JSON: \(detail)"
        case .decodingFailed(let detail): return "IR decoding failed: \(detail)"
        case .unsupportedVersion(let v): return "Unsupported IR version: \(v)"
        }
    }
}

/// Parses JSON strings into `FlexKitIR` values.
///
/// Usage:
/// ```swift
/// let ir = try IRParser.parse(json: jsonString)
/// ```
public struct IRParser: Sendable {
    public init() {}

    /// Parses a JSON string into a `FlexKitIR`.
    ///
    /// - Parameter json: The JSON string produced by the FlexKit compiler.
    /// - Returns: The decoded `FlexKitIR`.
    /// - Throws: `IRParserError` if the JSON is malformed or does not match the IR schema.
    public static func parse(json: String) throws -> FlexKitIR {
        guard let data = json.data(using: .utf8) else {
            throw IRParserError.invalidJSON("Cannot encode string as UTF-8")
        }
        return try parse(data: data)
    }

    /// Parses JSON `Data` into a `FlexKitIR`.
    public static func parse(data: Data) throws -> FlexKitIR {
        let decoder = JSONDecoder()
        do {
            let ir = try decoder.decode(FlexKitIR.self, from: data)
            try validate(ir)
            return ir
        } catch let error as IRParserError {
            throw error
        } catch let error as DecodingError {
            throw IRParserError.decodingFailed(describeDecodingError(error))
        } catch {
            throw IRParserError.decodingFailed(error.localizedDescription)
        }
    }

    /// Parses a JSON file at the given URL.
    public static func parse(url: URL) throws -> FlexKitIR {
        let data = try Data(contentsOf: url)
        return try parse(data: data)
    }

    // MARK: - Validation

    /// Validates that the IR is well-formed.
    public static func validate(_ ir: FlexKitIR) throws {
        guard ir.version == "1.0" else {
            throw IRParserError.unsupportedVersion(ir.version)
        }
        guard ir.type == "component" else {
            throw IRParserError.decodingFailed("Expected type 'component', got '\(ir.type)'")
        }
        guard !ir.name.isEmpty else {
            throw IRParserError.decodingFailed("Component name must not be empty")
        }
    }

    // MARK: - Helpers

    private static func describeDecodingError(_ error: DecodingError) -> String {
        switch error {
        case .typeMismatch(let type, let context):
            return "Type mismatch for \(type): \(context.debugDescription) at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
        case .valueNotFound(let type, let context):
            return "Missing \(type): \(context.debugDescription) at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
        case .keyNotFound(let key, let context):
            return "Missing key '\(key.stringValue)' at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
        case .dataCorrupted(let context):
            return "Data corrupted: \(context.debugDescription) at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
        @unknown default:
            return error.localizedDescription
        }
    }
}
