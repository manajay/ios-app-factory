import Foundation
import AgentRuntime
import FlexRenderer

/// Errors that can occur during Agent workflow operations.
public enum AgentWorkflowError: Error, LocalizedError, Sendable {
    /// The workflow was cancelled by the user.
    case cancelled
    /// A step in the workflow failed.
    case stepFailed(String)
    /// The compilation step failed.
    case compileError(String)
    /// The rendering step failed.
    case renderError(String)
    /// The feedback step timed out.
    case feedbackTimeout

    public var errorDescription: String? {
        switch self {
        case .cancelled: return "Workflow cancelled"
        case .stepFailed(let msg): return "Step failed: \(msg)"
        case .compileError(let msg): return "Compile error: \(msg)"
        case .renderError(let msg): return "Render error: \(msg)"
        case .feedbackTimeout: return "Feedback timeout"
        }
    }
}

/// User feedback on a generated preview.
public enum UserFeedback: Sendable, Equatable {
    /// The user is satisfied with the result.
    case satisfied
    /// The user wants changes, with an optional description.
    case needsChanges(String)
}

/// The result of rendering a preview.
public struct PreviewResult: Sendable {
    /// The JSON IR string that was rendered.
    public let irJSON: String

    /// The parsed IR.
    public let ir: FlexKitIR

    /// A description of the preview.
    public let description: String

    public init(irJSON: String, ir: FlexKitIR, description: String) {
        self.irJSON = irJSON
        self.ir = ir
        self.description = description
    }
}

/// The result of compiling generated code.
public struct CompileResult: Sendable {
    /// The compiled JSON IR string.
    public let irJSON: String

    /// The parsed IR.
    public let ir: FlexKitIR

    /// Compilation logs.
    public let logs: [String]

    public init(irJSON: String, ir: FlexKitIR, logs: [String] = []) {
        self.irJSON = irJSON
        self.ir = ir
        self.logs = logs
    }
}

/// The result of a complete Agent development workflow.
public struct DevelopResult: Sendable {
    /// The parsed requirement.
    public let requirement: Requirement

    /// The generated code (JSON IR).
    public let code: GeneratedCode

    /// The compilation result.
    public let compileResult: CompileResult

    /// The preview result.
    public let previewResult: PreviewResult

    /// The user's feedback.
    public let feedback: UserFeedback

    public init(
        requirement: Requirement,
        code: GeneratedCode,
        compileResult: CompileResult,
        previewResult: PreviewResult,
        feedback: UserFeedback
    ) {
        self.requirement = requirement
        self.code = code
        self.compileResult = compileResult
        self.previewResult = previewResult
        self.feedback = feedback
    }
}
