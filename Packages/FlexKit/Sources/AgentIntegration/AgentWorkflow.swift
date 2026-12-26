import Foundation
import AgentRuntime
import FlexRenderer

/// A protocol for the compiler bridge used by the Agent workflow.
///
/// The FlexKit compiler is implemented in TypeScript; this protocol allows
/// the workflow to be tested with a mock compiler and to be swapped for a
/// native implementation in the future.
public protocol FlexCompilerBridge: Sendable {
    /// Compiles a JSON component config string into a FlexKitIR JSON string.
    func compile(jsonConfig: String) async throws -> (irJSON: String, ir: FlexKitIR, logs: [String])
}

/// A mock compiler bridge that converts a simple component config into a
/// minimal `FlexKitIR`. Used for testing and when the TypeScript compiler is
/// not available.
public final class MockCompilerBridge: FlexCompilerBridge {
    public init() {}

    public func compile(jsonConfig: String) async throws -> (irJSON: String, ir: FlexKitIR, logs: [String]) {
        guard let data = jsonConfig.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AgentWorkflowError.compileError("Invalid JSON config")
        }

        let type = dict["type"] as? String ?? "View"
        let props = (dict["props"] as? [String: Any]) ?? [:]

        // Build a minimal NodeDescriptor from the config
        var irProps: [String: IRValue] = [:]
        for (key, value) in props {
            irProps[key] = Self.convertToIRValue(value)
        }

        let children: [IRChild]
        if let childrenArray = dict["children"] as? [[String: Any]] {
            children = childrenArray.map { childDict in
                let childType = childDict["type"] as? String ?? "Text"
                var childProps: [String: IRValue] = [:]
                if let childPropsDict = childDict["props"] as? [String: Any] {
                    for (k, v) in childPropsDict {
                        childProps[k] = Self.convertToIRValue(v)
                    }
                }
                let childNode = NodeDescriptor(type: childType, props: childProps)
                return IRChild.node(childNode)
            }
        } else if let text = props["text"] as? String {
            children = [.text(text)]
        } else {
            children = []
        }

        let root = NodeDescriptor(type: type, props: irProps, children: children)
        let ir = FlexKitIR(name: type, root: root)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let irData = try encoder.encode(ir)
        let irJSON = String(data: irData, encoding: .utf8) ?? "{}"

        return (irJSON: irJSON, ir: ir, logs: ["Compiled \(type) component"])
    }

    private static func convertToIRValue(_ value: Any) -> IRValue {
        if let s = value as? String { return .string(s) }
        if let b = value as? Bool { return .bool(b) }
        if let i = value as? Int { return .int(i) }
        if let d = value as? Double { return .double(d) }
        if let arr = value as? [Any] { return .array(arr.map { convertToIRValue($0) }) }
        if let dict = value as? [String: Any] {
            return .object(dict.mapValues { convertToIRValue($0) })
        }
        return .null
    }
}

/// The main Agent workflow that orchestrates the end-to-end development process.
///
/// Usage:
/// ```swift
/// let workflow = AgentWorkflow()
/// let result = try await workflow.develop(requirement: "Create a weather widget")
/// ```
public final class AgentWorkflow: @unchecked Sendable {
    /// The agent runtime for LLM interactions.
    private let agentRuntime: AgentRuntime

    /// The compiler bridge.
    private let compiler: FlexCompilerBridge

    /// Callback invoked when a workflow step starts or completes.
    public var onProgress: ((WorkflowStep, Bool) -> Void)?

    /// Continuation for waiting on user feedback.
    private var feedbackContinuation: CheckedContinuation<UserFeedback, Never>?

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The steps in the workflow.
    public enum WorkflowStep: Int, CaseIterable, Sendable {
        case understandRequirement = 0
        case generateCode = 1
        case compileCode = 2
        case renderPreview = 3
        case waitForFeedback = 4
    }

    /// Creates a new Agent workflow.
    ///
    /// - Parameters:
    ///   - agentRuntime: The agent runtime to use.
    ///   - compiler: The compiler bridge to use (defaults to `MockCompilerBridge`).
    public init(agentRuntime: AgentRuntime = .shared, compiler: FlexCompilerBridge? = nil) {
        self.agentRuntime = agentRuntime
        self.compiler = compiler ?? MockCompilerBridge()
    }

    /// Executes the complete Agent development workflow.
    ///
    /// - Parameter requirement: The user's natural language requirement.
    /// - Returns: The complete develop result including feedback.
    /// - Throws: `AgentWorkflowError` if any step fails.
    public func develop(requirement: String) async throws -> DevelopResult {
        // Step 1: Understand requirement
        let req = try await understandRequirement(requirement)

        // Step 2: Generate code
        let code = try await generateCode(requirement: req)

        // Step 3: Compile code
        let compileResult = try await compileCode(code: code)

        // Step 4: Render preview
        let previewResult = try await renderPreview(result: compileResult)

        // Step 5: Wait for feedback
        let feedback = await waitForFeedback()

        return DevelopResult(
            requirement: req,
            code: code,
            compileResult: compileResult,
            previewResult: previewResult,
            feedback: feedback
        )
    }

    /// Step 1: Understand the user's requirement using the LLM.
    public func understandRequirement(_ input: String) async throws -> Requirement {
        onProgress?(.understandRequirement, false)
        let requirement = try await agentRuntime.understandRequirement(input)
        onProgress?(.understandRequirement, true)
        return requirement
    }

    /// Step 2: Generate code based on the requirement.
    public func generateCode(requirement: Requirement) async throws -> GeneratedCode {
        onProgress?(.generateCode, false)
        let code = try await agentRuntime.generateCode(requirement: requirement)
        onProgress?(.generateCode, true)
        return code
    }

    /// Step 3: Compile the generated code into JSON IR.
    public func compileCode(code: GeneratedCode) async throws -> CompileResult {
        onProgress?(.compileCode, false)
        let result = try await compiler.compile(jsonConfig: code.jsonString)
        let compileResult = CompileResult(irJSON: result.irJSON, ir: result.ir, logs: result.logs)
        onProgress?(.compileCode, true)
        return compileResult
    }

    /// Step 4: Render the compiled IR into a preview.
    public func renderPreview(result: CompileResult) async throws -> PreviewResult {
        onProgress?(.renderPreview, false)
        let preview = PreviewResult(
            irJSON: result.irJSON,
            ir: result.ir,
            description: "Preview of \(result.ir.name)"
        )
        onProgress?(.renderPreview, true)
        return preview
    }

    /// Step 5: Wait for user feedback.
    ///
    /// This method suspends until `submitFeedback(_:)` is called.
    public func waitForFeedback() async -> UserFeedback {
        onProgress?(.waitForFeedback, false)
        let feedback = await withCheckedContinuation { continuation in
            lock.lock()
            feedbackContinuation = continuation
            lock.unlock()
        }
        onProgress?(.waitForFeedback, true)
        return feedback
    }

    /// Submits user feedback to unblock the workflow.
    ///
    /// - Parameter feedback: The user's feedback.
    public func submitFeedback(_ feedback: UserFeedback) {
        lock.lock()
        let continuation = feedbackContinuation
        feedbackContinuation = nil
        lock.unlock()
        continuation?.resume(returning: feedback)
    }
}
