import Foundation
import Combine
import SecurityKit

/// Transfer view model — drives the FormKit-based transfer form.
///
/// Demonstrates:
/// - FormSchema.transferForm() for dynamic form definition
/// - FormValidator for real-time field validation
/// - Value binding between UI fields and form state
final class TransferViewModel {

    // MARK: - State

    @Published var fieldValues: [String: String] = [:]
    @Published var validationErrors: [String: String] = [:]
    @Published var isSubmitting = false
    @Published var submitResult: String?

    // MARK: - Form

    let schema: FormSchema
    private let validator = FormValidator()

    init() {
        // Use the predefined banking transfer form
        self.schema = FormSchema.transferForm()
    }

    // MARK: - Validation

    /// Real-time validation for a single field.
    func validateField(fieldId: String, value: String?) {
        guard let field = schema.field(id: fieldId) else { return }
        let error = validator.validateFieldRealtime(field, value: value)
        validationErrors[fieldId] = error
    }

    /// Validate the entire form before submission.
    func validateAll() -> Bool {
        let result = validator.validate(schema: schema, values: fieldValues)
        // Clear old errors and set new ones
        validationErrors = [:]
        for (fieldId, errors) in result.errors {
            validationErrors[fieldId] = errors.first?.message
        }
        return result.isValid
    }

    // MARK: - Submission

    func submit() {
        guard validateAll() else { return }

        isSubmitting = true
        // In production: send to server via signed APIService request
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.isSubmitting = false
            self?.submitResult = "Transfer submitted successfully"
        }
    }
}
