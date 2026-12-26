import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Errors that can occur during PreviewEngine operations.
public enum PreviewEngineError: Error, LocalizedError, Sendable {
    /// The component type is not recognized.
    case unknownComponentType(String)
    /// The component configuration is invalid.
    case invalidConfig(String)
    /// The component failed to render.
    case renderError(String)

    public var errorDescription: String? {
        switch self {
        case .unknownComponentType(let type): return "Unknown component type: \(type)"
        case .invalidConfig(let msg): return "Invalid config: \(msg)"
        case .renderError(let msg): return "Render error: \(msg)"
        }
    }
}

/// A configuration for a UI component.
public struct ComponentConfig: Codable, Sendable, Equatable {
    /// The component type (View, Text, Button, Image, Input, Stack, ScrollView, List).
    public let type: String

    /// The component properties.
    public let props: [String: AnyCodableValue]

    /// Child components (for container types).
    public let children: [ComponentConfig]?

    /// Creates a new component configuration.
    public init(type: String, props: [String: AnyCodableValue] = [:], children: [ComponentConfig]? = nil) {
        self.type = type
        self.props = props
        self.children = children
    }

    /// Creates a component config from a dictionary.
    public init?(from dict: [String: Any]) {
        guard let type = dict["type"] as? String else { return nil }
        self.type = type

        if let propsDict = dict["props"] as? [String: Any] {
            self.props = propsDict.mapValues { AnyCodableValue($0) }
        } else {
            self.props = [:]
        }

        if let childrenArray = dict["children"] as? [[String: Any]] {
            self.children = childrenArray.compactMap { ComponentConfig(from: $0) }
        } else {
            self.children = nil
        }
    }
}

/// A type-erased Codable value for JSON serialization.
public struct AnyCodableValue: Codable, Sendable, Equatable {
    public let value: Any

    public init(_ value: Any) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodableValue].self) {
            value = array.map { $0.value }
        } else if let dict = try? container.decode([String: AnyCodableValue].self) {
            value = dict.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported type")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()

        switch value {
        case is NSNull:
            try container.encodeNil()
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodableValue($0) })
        case let dict as [String: Any]:
            try container.encode(dict.mapValues { AnyCodableValue($0) })
        default:
            try container.encodeNil()
        }
    }

    public static func == (lhs: AnyCodableValue, rhs: AnyCodableValue) -> Bool {
        switch (lhs.value, rhs.value) {
        case (is NSNull, is NSNull): return true
        case (let l as Bool, let r as Bool): return l == r
        case (let l as Int, let r as Int): return l == r
        case (let l as Double, let r as Double): return l == r
        case (let l as String, let r as String): return l == r
        default: return false
        }
    }

    /// Gets the value as a String.
    public var stringValue: String? { value as? String }

    /// Gets the value as an Int.
    public var intValue: Int? { value as? Int }

    /// Gets the value as a Double.
    public var doubleValue: Double? { value as? Double }

    /// Gets the value as a Bool.
    public var boolValue: Bool? { value as? Bool }
}
