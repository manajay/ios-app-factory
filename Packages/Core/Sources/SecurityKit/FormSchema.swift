import Foundation

/// A complete form definition that can be loaded from JSON.
///
/// Banking pattern: Backend sends form schema as JSON,
/// app renders it dynamically without requiring an update.
public struct FormSchema: Codable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let fields: [FormField]
    public let submitTitle: String?

    public init(
        id: String,
        title: String,
        subtitle: String? = nil,
        fields: [FormField],
        submitTitle: String? = "提交"
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.fields = fields
        self.submitTitle = submitTitle
    }

    // MARK: - JSON Loading

    /// Load a form schema from JSON data.
    public static func fromJSON(_ data: Data) throws -> FormSchema {
        try JSONDecoder().decode(FormSchema.self, from: data)
    }

    /// Load a form schema from a JSON string.
    public static func fromJSON(_ string: String) throws -> FormSchema {
        guard let data = string.data(using: .utf8) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [], debugDescription: "Invalid UTF-8")
            )
        }
        return try fromJSON(data)
    }

    /// Export to JSON data.
    public func toJSON(pretty: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        if pretty { encoder.outputFormatting = .prettyPrinted }
        return try encoder.encode(self)
    }

    // MARK: - Field Access

    /// Get a field by ID.
    public func field(id: String) -> FormField? {
        fields.first { $0.id == id }
    }

    /// Get all visible fields given current context.
    public func visibleFields(context: [String: String]) -> [FormField] {
        fields.filter { $0.isVisible(context: context) }
    }

    // MARK: - Predefined Banking Forms

    /// Transfer form schema (转账表单).
    public static func transferForm() -> FormSchema {
        FormSchema(
            id: "transfer",
            title: "转账汇款",
            subtitle: "请输入转账信息",
            fields: [
                FormField(
                    id: "payee_name",
                    type: .text,
                    title: "收款人姓名",
                    placeholder: "请输入收款人姓名",
                    isRequired: true,
                    rules: [.required(), .minLength(2), .maxLength(30)]
                ),
                FormField(
                    id: "payee_card",
                    type: .bankCard,
                    title: "收款卡号",
                    placeholder: "请输入银行卡号",
                    isRequired: true,
                    rules: [.required(), .bankCard()],
                    formatPattern: "#### #### #### ####"
                ),
                FormField(
                    id: "amount",
                    type: .number,
                    title: "转账金额",
                    placeholder: "请输入金额",
                    isRequired: true,
                    rules: [.required(), .range(0.01, 500_000, message: "转账金额为 0.01 - 500,000")]
                ),
                FormField(
                    id: "remark",
                    type: .text,
                    title: "附言",
                    placeholder: "选填",
                    isRequired: false,
                    maxLength: 50
                ),
            ],
            submitTitle: "确认转账"
        )
    }

    /// Account opening form (开户表单).
    public static func accountOpeningForm() -> FormSchema {
        FormSchema(
            id: "account_opening",
            title: "开户申请",
            fields: [
                FormField(
                    id: "real_name",
                    type: .text,
                    title: "真实姓名",
                    placeholder: "请输入身份证上的姓名",
                    isRequired: true,
                    rules: [.required(), .minLength(2)]
                ),
                FormField(
                    id: "id_card",
                    type: .idCard,
                    title: "身份证号",
                    placeholder: "请输入18位身份证号",
                    isRequired: true,
                    rules: [.required(), .idCard()]
                ),
                FormField(
                    id: "phone",
                    type: .phone,
                    title: "手机号",
                    placeholder: "请输入手机号",
                    isRequired: true,
                    rules: [.required(), .phone()]
                ),
                FormField(
                    id: "account_type",
                    type: .picker,
                    title: "账户类型",
                    isRequired: true,
                    rules: [.required()],
                    options: [
                        FormFieldOption(label: "储蓄卡", value: "debit"),
                        FormFieldOption(label: "信用卡", value: "credit"),
                    ]
                ),
            ],
            submitTitle: "提交申请"
        )
    }
}
