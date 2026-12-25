import Foundation

/// Validates form fields against their rules and returns validation results.
///
/// Usage:
/// ```swift
/// let validator = FormValidator()
/// let result = validator.validate(schema: formSchema, values: currentValues)
/// if result.isValid {
///     // Submit form
/// } else {
///     // Show errors: result.errors
/// }
/// ```
public struct FormValidator {

    // MARK: - Types

    /// Result of form validation.
    public struct ValidationResult {
        public let isValid: Bool
        public let errors: [String: [ValidationError]]

        /// All error messages, flattened.
        public var allMessages: [String] {
            errors.values.flatMap { $0.map { $0.message } }
        }

        /// Errors for a specific field.
        public func errors(for fieldId: String) -> [ValidationError] {
            errors[fieldId] ?? []
        }
    }

    public struct ValidationError: Equatable {
        public let fieldId: String
        public let rule: ValidationRule.RuleType
        public let message: String

        public init(fieldId: String, rule: ValidationRule.RuleType, message: String) {
            self.fieldId = fieldId
            self.rule = rule
            self.message = message
        }
    }

    // MARK: - Init

    public init() {}

    // MARK: - Validation

    /// Validate all fields in a schema against current values.
    public func validate(schema: FormSchema, values: [String: String]) -> ValidationResult {
        var errors: [String: [ValidationError]] = [:]

        for field in schema.fields {
            // Skip invisible fields
            guard field.isVisible(context: values) else { continue }

            let value = values[field.id] ?? field.value

            // Collect all validation errors for this field
            var fieldErrors: [ValidationError] = []

            // Required check
            if field.isRequired {
                let requiredRule = ValidationRule.required()
                if !requiredRule.validate(value) {
                    fieldErrors.append(ValidationError(
                        fieldId: field.id,
                        rule: .required,
                        message: requiredRule.message
                    ))
                }
            }

            // Only run other rules if there's a value
            if let value = value, !value.isEmpty {
                // Length rules from field definition
                if let minLength = field.minLength {
                    let rule = ValidationRule.minLength(minLength)
                    if !rule.validate(value) {
                        fieldErrors.append(ValidationError(
                            fieldId: field.id,
                            rule: .minLength,
                            message: rule.message
                        ))
                    }
                }

                if let maxLength = field.maxLength {
                    let rule = ValidationRule.maxLength(maxLength)
                    if !rule.validate(value) {
                        fieldErrors.append(ValidationError(
                            fieldId: field.id,
                            rule: .maxLength,
                            message: rule.message
                        ))
                    }
                }

                // Custom rules
                for rule in field.rules where rule.type != .required {
                    if !rule.validate(value) {
                        fieldErrors.append(ValidationError(
                            fieldId: field.id,
                            rule: rule.type,
                            message: rule.message
                        ))
                    }
                }
            }

            if !fieldErrors.isEmpty {
                errors[field.id] = fieldErrors
            }
        }

        return ValidationResult(isValid: errors.isEmpty, errors: errors)
    }

    /// Validate a single field.
    public func validate(field: FormField, value: String?) -> [ValidationError] {
        var errors: [ValidationError] = []

        if field.isRequired {
            let rule = ValidationRule.required()
            if !rule.validate(value) {
                errors.append(ValidationError(fieldId: field.id, rule: .required, message: rule.message))
            }
        }

        if let value = value, !value.isEmpty {
            for rule in field.rules where rule.type != .required {
                if !rule.validate(value) {
                    errors.append(ValidationError(fieldId: field.id, rule: rule.type, message: rule.message))
                }
            }
        }

        return errors
    }

    // MARK: - Real-time Validation

    /// Validate a single value as the user types.
    /// Returns the first error, or nil if valid.
    public func validateFieldRealtime(_ field: FormField, value: String?) -> String? {
        let errors = validate(field: field, value: value)
        return errors.first?.message
    }
}
