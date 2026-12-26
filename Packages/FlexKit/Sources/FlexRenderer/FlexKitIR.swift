import Foundation

// MARK: - FlexKitIR (Swift mirror of the TypeScript IR types)

/// The top-level JSON Intermediate Representation produced by the FlexKit compiler.
///
/// This is the Swift counterpart of the TypeScript `FlexKitIR` interface defined in
/// `Packages/flexkit-compiler/src/ir/types.ts`. It is `Codable` so that it can be
/// decoded directly from the JSON output of the compiler.
public struct FlexKitIR: Codable, Sendable, Equatable {
    public let version: String
    public let type: String
    public let name: String
    public let props: [PropDefinition]
    public let state: [StateDefinition]
    public let effects: [EffectDefinition]
    public let root: NodeDescriptor
    public let styles: [String: Style]
    public let bindings: [String: IRBinding]

    public init(
        version: String = "1.0",
        type: String = "component",
        name: String,
        props: [PropDefinition] = [],
        state: [StateDefinition] = [],
        effects: [EffectDefinition] = [],
        root: NodeDescriptor,
        styles: [String: Style] = [:],
        bindings: [String: IRBinding] = [:]
    ) {
        self.version = version
        self.type = type
        self.name = name
        self.props = props
        self.state = state
        self.effects = effects
        self.root = root
        self.styles = styles
        self.bindings = bindings
    }
}

// MARK: - PropDefinition

public struct PropDefinition: Codable, Sendable, Equatable {
    public let name: String
    public let type: PropType
    public let required: Bool?
    public let `default`: IRValue?

    public init(name: String, type: PropType, required: Bool? = nil, default: IRValue? = nil) {
        self.name = name
        self.type = type
        self.required = required
        self.default = `default`
    }
}

public enum PropType: String, Codable, Sendable {
    case string, number, boolean, object, array, function
}

// MARK: - StateDefinition

public struct StateDefinition: Codable, Sendable, Equatable {
    public let name: String
    public let type: StateType
    public let initial: IRValue

    public init(name: String, type: StateType, initial: IRValue) {
        self.name = name
        self.type = type
        self.initial = initial
    }
}

public enum StateType: String, Codable, Sendable {
    case string, number, boolean, object, array
}

// MARK: - EffectDefinition

public struct EffectDefinition: Codable, Sendable, Equatable {
    public let trigger: [String]
    public let action: EffectAction
    public let onSuccess: EffectAction?
    public let onError: EffectAction?

    public init(trigger: [String], action: EffectAction, onSuccess: EffectAction? = nil, onError: EffectAction? = nil) {
        self.trigger = trigger
        self.action = action
        self.onSuccess = onSuccess
        self.onError = onError
    }
}

public struct EffectAction: Codable, Sendable, Equatable {
    public let type: EffectActionType
    public let url: String?
    public let key: String?
    public let value: IRValue?
    public let body: [String: IRValue]?
    public let params: [String: IRValue]?

    public init(
        type: EffectActionType,
        url: String? = nil,
        key: String? = nil,
        value: IRValue? = nil,
        body: [String: IRValue]? = nil,
        params: [String: IRValue]? = nil
    ) {
        self.type = type
        self.url = url
        self.key = key
        self.value = value
        self.body = body
        self.params = params
    }
}

public enum EffectActionType: String, Codable, Sendable {
    case httpGet, httpPost, setState, navigate, callback, noop
}

// MARK: - NodeDescriptor

public struct NodeDescriptor: Codable, Sendable, Equatable {
    public let type: String
    public let props: [String: IRValue]
    public let children: [IRChild]
    public let condition: Expression?
    public let loop: LoopDescriptor?

    public init(
        type: String,
        props: [String: IRValue] = [:],
        children: [IRChild] = [],
        condition: Expression? = nil,
        loop: LoopDescriptor? = nil
    ) {
        self.type = type
        self.props = props
        self.children = children
        self.condition = condition
        self.loop = loop
    }

    // Custom Codable to tolerate missing optional fields
    private enum CodingKeys: String, CodingKey {
        case type, props, children, condition, loop
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decode(String.self, forKey: .type)
        self.props = try container.decodeIfPresent([String: IRValue].self, forKey: .props) ?? [:]
        self.children = try container.decodeIfPresent([IRChild].self, forKey: .children) ?? []
        self.condition = try container.decodeIfPresent(Expression.self, forKey: .condition)
        self.loop = try container.decodeIfPresent(LoopDescriptor.self, forKey: .loop)
    }
}

/// A child of a NodeDescriptor — either a nested node or a text string.
public enum IRChild: Codable, Sendable, Equatable {
    case node(NodeDescriptor)
    case text(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            self = .text(text)
        } else {
            let node = try container.decode(NodeDescriptor.self)
            self = .node(node)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .text(let text):
            try container.encode(text)
        case .node(let node):
            try container.encode(node)
        }
    }
}

// MARK: - Expression

public struct Expression: Codable, Sendable, Equatable {
    public let type: ExpressionType
    public let value: IRValue
    public let dependencies: [String]?

    public init(type: ExpressionType, value: IRValue, dependencies: [String]? = nil) {
        self.type = type
        self.value = value
        self.dependencies = dependencies
    }
}

public enum ExpressionType: String, Codable, Sendable {
    case binding, literal, ternary, comparison, logical, template
}

// MARK: - LoopDescriptor

public struct LoopDescriptor: Codable, Sendable, Equatable {
    public let source: Expression
    public let item: String
    public let index: String
    public let key: String

    public init(source: Expression, item: String, index: String, key: String) {
        self.source = source
        self.item = item
        self.index = index
        self.key = key
    }
}

// MARK: - Style

/// A style dictionary: keys map to numeric or string values.
public typealias Style = [String: IRValue]

// MARK: - Binding

public struct IRBinding: Codable, Sendable, Equatable {
    public let source: BindingSource
    public let key: String

    public init(source: BindingSource, key: String) {
        self.source = source
        self.key = key
    }
}

public enum BindingSource: String, Codable, Sendable {
    case props, state, styles, computed
}

// MARK: - IRValue (type-erased JSON value)

/// A type-erased value that can represent any JSON-compatible type.
///
/// `IRValue` is used throughout the IR to represent props, state values, style values,
/// and expression values. It is `Codable` and `Equatable`.
public enum IRValue: Codable, Sendable, Equatable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([IRValue])
    case object([String: IRValue])

    // MARK: Codable

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            // Must decode Bool before Int because Bool decodes as Int on some platforms
            self = .bool(bool)
        } else if let int = try? container.decode(Int.self) {
            self = .int(int)
        } else if let double = try? container.decode(Double.self) {
            self = .double(double)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([IRValue].self) {
            self = .array(array)
        } else if let dict = try? container.decode([String: IRValue].self) {
            self = .object(dict)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value type"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null:
            try container.encodeNil()
        case .bool(let v):
            try container.encode(v)
        case .int(let v):
            try container.encode(v)
        case .double(let v):
            try container.encode(v)
        case .string(let v):
            try container.encode(v)
        case .array(let v):
            try container.encode(v)
        case .object(let v):
            try container.encode(v)
        }
    }

    // MARK: Convenience accessors

    public var stringValue: String? {
        if case .string(let v) = self { return v }
        return nil
    }

    public var boolValue: Bool? {
        if case .bool(let v) = self { return v }
        return nil
    }

    public var intValue: Int? {
        if case .int(let v) = self { return v }
        return nil
    }

    public var doubleValue: Double? {
        switch self {
        case .double(let v): return v
        case .int(let v): return Double(v)
        default: return nil
        }
    }

    public var arrayValue: [IRValue]? {
        if case .array(let v) = self { return v }
        return nil
    }

    public var objectValue: [String: IRValue]? {
        if case .object(let v) = self { return v }
        return nil
    }

    public var isNull: Bool {
        if case .null = self { return true }
        return false
    }

    /// Returns the underlying Any value for bridging.
    public var anyValue: Any {
        switch self {
        case .null: return NSNull()
        case .bool(let v): return v
        case .int(let v): return v
        case .double(let v): return v
        case .string(let v): return v
        case .array(let v): return v.map { $0.anyValue }
        case .object(let v): return v.mapValues { $0.anyValue }
        }
    }
}
