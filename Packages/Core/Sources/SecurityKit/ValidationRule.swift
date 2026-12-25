import Foundation

/// Validation rules for form fields.
///
/// Banking pattern: Built-in validators for common financial fields
/// (bank card Luhn check, ID card format, phone number, etc.)
public struct ValidationRule: Codable, Equatable {

    // MARK: - Types

    public enum RuleType: String, Codable {
        case required       // 必填
        case minLength      // 最小长度
        case maxLength      // 最大长度
        case pattern        // 正则匹配
        case phone          // 手机号格式
        case idCard         // 身份证号格式
        case bankCard       // 银行卡号 (Luhn)
        case email          // 邮箱格式
        case range          // 数值范围
        case custom         // 自定义
    }

    // MARK: - Properties

    public let type: RuleType
    public let message: String
    public let param: String?

    // MARK: - Init

    public init(type: RuleType, message: String, param: String? = nil) {
        self.type = type
        self.message = message
        self.param = param
    }

    // MARK: - Convenience Constructors

    public static func required(_ message: String = "此项为必填") -> ValidationRule {
        ValidationRule(type: .required, message: message)
    }

    public static func minLength(_ length: Int, message: String? = nil) -> ValidationRule {
        ValidationRule(type: .minLength, message: message ?? "最少 \(length) 个字符", param: String(length))
    }

    public static func maxLength(_ length: Int, message: String? = nil) -> ValidationRule {
        ValidationRule(type: .maxLength, message: message ?? "最多 \(length) 个字符", param: String(length))
    }

    public static func pattern(_ regex: String, message: String = "格式不正确") -> ValidationRule {
        ValidationRule(type: .pattern, message: message, param: regex)
    }

    public static func phone(_ message: String = "手机号格式不正确") -> ValidationRule {
        ValidationRule(type: .phone, message: message)
    }

    public static func idCard(_ message: String = "身份证号格式不正确") -> ValidationRule {
        ValidationRule(type: .idCard, message: message)
    }

    public static func bankCard(_ message: String = "银行卡号格式不正确") -> ValidationRule {
        ValidationRule(type: .bankCard, message: message)
    }

    public static func email(_ message: String = "邮箱格式不正确") -> ValidationRule {
        ValidationRule(type: .email, message: message)
    }

    public static func range(_ min: Double, _ max: Double, message: String? = nil) -> ValidationRule {
        ValidationRule(type: .range, message: message ?? "数值范围为 \(min) - \(max)", param: "\(min),\(max)")
    }

    // MARK: - Validation

    /// Validate a value against this rule.
    public func validate(_ value: String?) -> Bool {
        switch type {
        case .required:
            return value != nil && !value!.isEmpty

        case .minLength:
            guard let length = param.flatMap(Int.init) else { return true }
            return (value ?? "").count >= length

        case .maxLength:
            guard let length = param.flatMap(Int.init) else { return true }
            return (value ?? "").count <= length

        case .pattern:
            guard let regex = param else { return true }
            guard let val = value else { return false }
            return val.range(of: regex, options: .regularExpression) != nil

        case .phone:
            return Self.isValidPhone(value)

        case .idCard:
            return Self.isValidIDCard(value)

        case .bankCard:
            return Self.isValidBankCard(value)

        case .email:
            return Self.isValidEmail(value)

        case .range:
            guard let param = param else { return true }
            let parts = param.split(separator: ",").compactMap { Double($0) }
            guard parts.count == 2, let num = Double(value ?? "") else { return false }
            return num >= parts[0] && num <= parts[1]

        case .custom:
            return true // Custom rules handled externally
        }
    }

    // MARK: - Built-in Validators

    /// Chinese phone number validation (11 digits, starts with 1).
    public static func isValidPhone(_ value: String?) -> Bool {
        guard let value = value else { return false }
        let digits = value.filter { $0.isNumber }
        guard digits.count == 11 else { return false }
        guard digits.first == "1" else { return false }
        return true
    }

    /// Chinese ID card validation (18 digits with checksum).
    public static func isValidIDCard(_ value: String?) -> Bool {
        guard let value = value, value.count == 18 else { return false }

        let chars = Array(value)
        // First 17 must be digits
        guard chars.prefix(17).allSatisfy({ $0.isNumber }) else { return false }

        // Last char can be digit or X
        let last = chars[17]
        guard last.isNumber || last == "X" || last == "x" else { return false }

        // Checksum validation (GB 11643-1999)
        let weights = [7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2]
        let checkCodes: [Character] = ["1", "0", "X", "9", "8", "7", "6", "5", "4", "3", "2"]

        var sum = 0
        for i in 0..<17 {
            guard let digit = chars[i].wholeNumberValue else { return false }
            sum += digit * weights[i]
        }

        let expectedCheck = checkCodes[sum % 11]
        return last.uppercased().first == expectedCheck
    }

    /// Bank card number validation (Luhn algorithm).
    public static func isValidBankCard(_ value: String?) -> Bool {
        guard let value = value else { return false }
        let digits = value.filter { $0.isNumber }
        guard digits.count >= 13 && digits.count <= 19 else { return false }
        return luhnCheck(digits)
    }

    /// Luhn algorithm for bank card number validation.
    public static func luhnCheck(_ number: String) -> Bool {
        let digits = number.compactMap { $0.wholeNumberValue }
        guard !digits.isEmpty else { return false }

        var sum = 0
        let reversed = digits.reversed().enumerated()

        for (index, digit) in reversed {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }

        return sum % 10 == 0
    }

    /// Email validation.
    public static func isValidEmail(_ value: String?) -> Bool {
        guard let value = value else { return false }
        let pattern = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return value.range(of: pattern, options: .regularExpression) != nil
    }
}
