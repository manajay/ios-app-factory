import Foundation

/// Defines a form field with its type, validation rules, and display properties.
///
/// Banking pattern: Fields are defined by backend JSON schema,
/// allowing dynamic form generation without app updates.
public struct FormField: Identifiable, Codable, Equatable {

    // MARK: - Types

    /// The type of input control for this field.
    public enum FieldType: String, Codable {
        case text           // 普通文本
        case number         // 数字 (金额/数量)
        case phone          // 手机号
        case idCard         // 身份证号
        case bankCard       // 银行卡号
        case password       // 密码 (secure)
        case date           // 日期选择
        case picker         // 选择器
        case checkbox       // 复选框
        case `switch`       // 开关
        case textarea       // 多行文本
        case label          // 纯展示 (不可编辑)
    }

    // MARK: - Properties

    public let id: String
    public let type: FieldType
    public let title: String
    public let placeholder: String?
    public let isRequired: Bool
    public let isEditable: Bool
    public let rules: [ValidationRule]

    /// Options for picker/checkbox fields.
    public let options: [FormFieldOption]?

    /// Default value.
    public let defaultValue: String?

    /// Current value (mutable).
    public var value: String?

    /// Maximum length (for text fields).
    public let maxLength: Int?

    /// Minimum length (for text fields).
    public let minLength: Int?

    /// Format pattern (e.g., "#### #### #### ####" for bank card).
    public let formatPattern: String?

    /// Visibility condition: field is visible only when this condition is met.
    public let visibleWhen: FormCondition?

    // MARK: - Init

    public init(
        id: String,
        type: FieldType,
        title: String,
        placeholder: String? = nil,
        isRequired: Bool = false,
        isEditable: Bool = true,
        rules: [ValidationRule] = [],
        options: [FormFieldOption]? = nil,
        defaultValue: String? = nil,
        value: String? = nil,
        maxLength: Int? = nil,
        minLength: Int? = nil,
        formatPattern: String? = nil,
        visibleWhen: FormCondition? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.placeholder = placeholder
        self.isRequired = isRequired
        self.isEditable = isEditable
        self.rules = rules
        self.options = options
        self.defaultValue = defaultValue
        self.value = value ?? defaultValue
        self.maxLength = maxLength
        self.minLength = minLength
        self.formatPattern = formatPattern
        self.visibleWhen = visibleWhen
    }

    // MARK: - Computed

    /// Whether the field is currently visible based on conditions.
    public func isVisible(context: [String: String]) -> Bool {
        guard let condition = visibleWhen else { return true }
        return condition.evaluate(context: context)
    }
}

// MARK: - FormFieldOption

public struct FormFieldOption: Codable, Equatable, Identifiable {
    public var id: String { value }
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

// MARK: - FormCondition

/// A condition for field visibility or validation.
public struct FormCondition: Codable, Equatable {
    public let fieldId: String
    public let op: Operator
    public let value: String

    public enum Operator: String, Codable {
        case equals = "eq"
        case notEquals = "neq"
        case contains = "contains"
        case notEmpty = "notEmpty"
        case empty = "empty"
    }

    public init(fieldId: String, op: Operator, value: String = "") {
        self.fieldId = fieldId
        self.op = op
        self.value = value
    }

    public func evaluate(context: [String: String]) -> Bool {
        let fieldValue = context[fieldId] ?? ""
        switch op {
        case .equals: return fieldValue == value
        case .notEquals: return fieldValue != value
        case .contains: return fieldValue.contains(value)
        case .notEmpty: return !fieldValue.isEmpty
        case .empty: return fieldValue.isEmpty
        }
    }
}
