import XCTest
@testable import SecurityKit

// MARK: - ValidationRule Tests

final class ValidationRuleTests: XCTestCase {

    // MARK: - Basic Rules

    func testRequiredRule() {
        let rule = ValidationRule.required()
        XCTAssertTrue(rule.validate("hello"))
        XCTAssertFalse(rule.validate(""))
        XCTAssertFalse(rule.validate(nil))
    }

    func testMinLengthRule() {
        let rule = ValidationRule.minLength(3)
        XCTAssertTrue(rule.validate("abc"))
        XCTAssertTrue(rule.validate("abcd"))
        XCTAssertFalse(rule.validate("ab"))
        XCTAssertFalse(rule.validate(""))
    }

    func testMaxLengthRule() {
        let rule = ValidationRule.maxLength(5)
        XCTAssertTrue(rule.validate("hello"))
        XCTAssertTrue(rule.validate("hi"))
        XCTAssertFalse(rule.validate("toolong"))
    }

    func testPatternRule() {
        let rule = ValidationRule.pattern("^[A-Z]{3}$")
        XCTAssertTrue(rule.validate("ABC"))
        XCTAssertFalse(rule.validate("abc"))
        XCTAssertFalse(rule.validate("ABCD"))
    }

    func testEmailRule() {
        XCTAssertTrue(ValidationRule.isValidEmail("test@example.com"))
        XCTAssertTrue(ValidationRule.isValidEmail("user.name@domain.co.uk"))
        XCTAssertFalse(ValidationRule.isValidEmail("not-email"))
        XCTAssertFalse(ValidationRule.isValidEmail("@domain.com"))
        XCTAssertFalse(ValidationRule.isValidEmail(nil))
    }

    func testRangeRule() {
        let rule = ValidationRule.range(1, 100)
        XCTAssertTrue(rule.validate("50"))
        XCTAssertTrue(rule.validate("1"))
        XCTAssertTrue(rule.validate("100"))
        XCTAssertFalse(rule.validate("0"))
        XCTAssertFalse(rule.validate("101"))
        XCTAssertFalse(rule.validate("abc"))
    }

    // MARK: - Banking Validators

    func testPhoneValidation() {
        XCTAssertTrue(ValidationRule.isValidPhone("13800138000"))
        XCTAssertTrue(ValidationRule.isValidPhone("15912345678"))
        XCTAssertFalse(ValidationRule.isValidPhone("2380013800")) // wrong prefix
        XCTAssertFalse(ValidationRule.isValidPhone("1380013800")) // too short
        XCTAssertFalse(ValidationRule.isValidPhone("138001380001")) // too long
        XCTAssertFalse(ValidationRule.isValidPhone(nil))
    }

    func testBankCardLuhn() {
        // Valid Luhn numbers
        XCTAssertTrue(ValidationRule.luhnCheck("4532015112830366"))
        XCTAssertTrue(ValidationRule.luhnCheck("79927398713"))
        XCTAssertTrue(ValidationRule.luhnCheck("4111111111111111"))
        XCTAssertTrue(ValidationRule.luhnCheck("5500000000000004"))
        XCTAssertTrue(ValidationRule.isValidBankCard("4111111111111111"))

        // Invalid
        XCTAssertFalse(ValidationRule.luhnCheck("79927398710"))
        XCTAssertFalse(ValidationRule.luhnCheck(""))
        XCTAssertFalse(ValidationRule.isValidBankCard(nil))
        XCTAssertFalse(ValidationRule.isValidBankCard("123")) // too short
    }

    func testIDCardValidation() {
        // Valid ID card (test number with correct checksum)
        XCTAssertTrue(ValidationRule.isValidIDCard("11010519491231002X"))

        // Invalid
        XCTAssertFalse(ValidationRule.isValidIDCard("110105194912310020")) // wrong checksum
        XCTAssertFalse(ValidationRule.isValidIDCard("11010519491231002")) // too short
        XCTAssertFalse(ValidationRule.isValidIDCard(nil))
        XCTAssertFalse(ValidationRule.isValidIDCard(""))
    }

    // MARK: - Codable

    func testRuleCodable() throws {
        let rule = ValidationRule.phone("手机号不正确")
        let data = try JSONEncoder().encode(rule)
        let decoded = try JSONDecoder().decode(ValidationRule.self, from: data)

        XCTAssertEqual(decoded.type, .phone)
        XCTAssertEqual(decoded.message, "手机号不正确")
    }
}

// MARK: - FormField Tests

final class FormFieldTests: XCTestCase {

    func testFieldCreation() {
        let field = FormField(
            id: "name",
            type: .text,
            title: "姓名",
            placeholder: "请输入姓名",
            isRequired: true,
            rules: [.required(), .minLength(2)]
        )

        XCTAssertEqual(field.id, "name")
        XCTAssertEqual(field.type, .text)
        XCTAssertEqual(field.title, "姓名")
        XCTAssertTrue(field.isRequired)
        XCTAssertEqual(field.rules.count, 2)
    }

    func testFieldCodable() throws {
        let field = FormField(
            id: "phone",
            type: .phone,
            title: "手机号",
            isRequired: true,
            rules: [.phone()]
        )

        let data = try JSONEncoder().encode(field)
        let decoded = try JSONDecoder().decode(FormField.self, from: data)

        XCTAssertEqual(decoded.id, field.id)
        XCTAssertEqual(decoded.type, field.type)
        XCTAssertEqual(decoded.isRequired, field.isRequired)
    }

    func testFieldVisibility() {
        let condition = FormCondition(fieldId: "type", op: .equals, value: "business")
        let field = FormField(
            id: "company_name",
            type: .text,
            title: "企业名称",
            visibleWhen: condition
        )

        // Visible when condition met
        XCTAssertTrue(field.isVisible(context: ["type": "business"]))
        // Not visible when condition not met
        XCTAssertFalse(field.isVisible(context: ["type": "personal"]))
    }

    func testFieldVisibilityNoCondition() {
        let field = FormField(id: "name", type: .text, title: "姓名")
        XCTAssertTrue(field.isVisible(context: [:]))
    }
}

// MARK: - FormSchema Tests

final class FormSchemaTests: XCTestCase {

    func testSchemaCreation() {
        let schema = FormSchema(
            id: "test",
            title: "测试表单",
            fields: [
                FormField(id: "name", type: .text, title: "姓名", isRequired: true),
                FormField(id: "phone", type: .phone, title: "手机号"),
            ]
        )

        XCTAssertEqual(schema.fields.count, 2)
        XCTAssertNotNil(schema.field(id: "name"))
        XCTAssertNil(schema.field(id: "nonexistent"))
    }

    func testSchemaJSONRoundtrip() throws {
        let schema = FormSchema.transferForm()
        let data = try schema.toJSON()
        let decoded = try FormSchema.fromJSON(data)

        XCTAssertEqual(decoded.id, schema.id)
        XCTAssertEqual(decoded.title, schema.title)
        XCTAssertEqual(decoded.fields.count, schema.fields.count)
    }

    func testTransferForm() {
        let schema = FormSchema.transferForm()
        XCTAssertEqual(schema.id, "transfer")
        XCTAssertEqual(schema.fields.count, 4)
        XCTAssertNotNil(schema.field(id: "payee_name"))
        XCTAssertNotNil(schema.field(id: "payee_card"))
        XCTAssertNotNil(schema.field(id: "amount"))
    }

    func testAccountOpeningForm() {
        let schema = FormSchema.accountOpeningForm()
        XCTAssertEqual(schema.id, "account_opening")
        XCTAssertEqual(schema.fields.count, 4)
        XCTAssertNotNil(schema.field(id: "id_card"))
    }

    func testVisibleFields() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "type", type: .picker, title: "类型"),
                FormField(
                    id: "company",
                    type: .text,
                    title: "企业",
                    visibleWhen: FormCondition(fieldId: "type", op: .equals, value: "business")
                ),
            ]
        )

        let business = schema.visibleFields(context: ["type": "business"])
        XCTAssertEqual(business.count, 2)

        let personal = schema.visibleFields(context: ["type": "personal"])
        XCTAssertEqual(personal.count, 1)
    }
}

// MARK: - FormValidator Tests

final class FormValidatorTests: XCTestCase {

    let validator = FormValidator()

    func testValidForm() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "name", type: .text, title: "姓名", isRequired: true, rules: [.minLength(2)]),
                FormField(id: "phone", type: .phone, title: "手机号", rules: [.phone()]),
            ]
        )

        let result = validator.validate(
            schema: schema,
            values: ["name": "张三", "phone": "13800138000"]
        )

        XCTAssertTrue(result.isValid)
        XCTAssertTrue(result.errors.isEmpty)
    }

    func testRequiredFieldMissing() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "name", type: .text, title: "姓名", isRequired: true),
            ]
        )

        let result = validator.validate(schema: schema, values: [:])
        XCTAssertFalse(result.isValid)
        XCTAssertEqual(result.errors["name"]?.count, 1)
        XCTAssertEqual(result.errors["name"]?.first?.rule, .required)
    }

    func testBankCardValidation() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "card", type: .bankCard, title: "卡号", rules: [.bankCard()]),
            ]
        )

        // Valid Luhn number
        let valid = validator.validate(schema: schema, values: ["card": "4532015112830366"])
        XCTAssertTrue(valid.isValid)

        // Invalid
        let invalid = validator.validate(schema: schema, values: ["card": "1234567890"])
        XCTAssertFalse(invalid.isValid)
    }

    func testPhoneValidation() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "phone", type: .phone, title: "手机号", rules: [.phone()]),
            ]
        )

        let valid = validator.validate(schema: schema, values: ["phone": "13800138000"])
        XCTAssertTrue(valid.isValid)

        let invalid = validator.validate(schema: schema, values: ["phone": "12345"])
        XCTAssertFalse(invalid.isValid)
    }

    func testIDCardValidation() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "id_card", type: .idCard, title: "身份证", rules: [.idCard()]),
            ]
        )

        let valid = validator.validate(schema: schema, values: ["id_card": "11010519491231002X"])
        XCTAssertTrue(valid.isValid)

        let invalid = validator.validate(schema: schema, values: ["id_card": "1234567890"])
        XCTAssertFalse(invalid.isValid)
    }

    func testMultipleErrors() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "name", type: .text, title: "姓名", isRequired: true, rules: [.minLength(2)]),
                FormField(id: "phone", type: .phone, title: "手机号", rules: [.phone()]),
            ]
        )

        let result = validator.validate(schema: schema, values: ["name": "", "phone": "12345"])
        XCTAssertFalse(result.isValid)
        XCTAssertFalse(result.errors.isEmpty)
        XCTAssertFalse(result.allMessages.isEmpty)
    }

    func testConditionalFieldValidation() {
        let schema = FormSchema(
            id: "test",
            title: "Test",
            fields: [
                FormField(id: "type", type: .picker, title: "类型"),
                FormField(
                    id: "company",
                    type: .text,
                    title: "企业名称",
                    isRequired: true,
                    visibleWhen: FormCondition(fieldId: "type", op: .equals, value: "business")
                ),
            ]
        )

        // Personal type — company not required
        let personal = validator.validate(schema: schema, values: ["type": "personal"])
        XCTAssertTrue(personal.isValid)

        // Business type — company required but missing
        let business = validator.validate(schema: schema, values: ["type": "business"])
        XCTAssertFalse(business.isValid)
    }

    func testRealtimeValidation() {
        let field = FormField(
            id: "name",
            type: .text,
            title: "姓名",
            isRequired: true,
            rules: [.minLength(2)]
        )

        XCTAssertNotNil(validator.validateFieldRealtime(field, value: nil))
        XCTAssertNotNil(validator.validateFieldRealtime(field, value: ""))
        XCTAssertNotNil(validator.validateFieldRealtime(field, value: "A"))
        XCTAssertNil(validator.validateFieldRealtime(field, value: "AB"))
    }

    func testTransferFormValidation() {
        let schema = FormSchema.transferForm()
        let validator = FormValidator()

        // Valid transfer
        let valid = validator.validate(
            schema: schema,
            values: [
                "payee_name": "张三",
                "payee_card": "4532015112830366",
                "amount": "1000"
            ]
        )
        XCTAssertTrue(valid.isValid)

        // Missing required fields
        let empty = validator.validate(schema: schema, values: [:])
        XCTAssertFalse(empty.isValid)
    }
}
