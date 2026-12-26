import Testing
import Foundation
@testable import AgentIntegration
@testable import AgentRuntime
@testable import FlexRenderer

@Suite("AgentWorkflow Types Tests")
struct AgentWorkflowTypesTests {
    @Test("UserFeedback satisfied can be created")
    func testSatisfiedFeedback() {
        let feedback = UserFeedback.satisfied
        #expect(feedback == .satisfied)
    }

    @Test("UserFeedback needsChanges can be created")
    func testNeedsChangesFeedback() {
        let feedback = UserFeedback.needsChanges("Make it blue")
        if case .needsChanges(let msg) = feedback {
            #expect(msg == "Make it blue")
        } else {
            Issue.record("Expected needsChanges")
        }
    }

    @Test("PreviewResult can be created")
    func testPreviewResult() {
        let ir = FlexKitIR(name: "Test", root: NodeDescriptor(type: "View"))
        let result = PreviewResult(irJSON: "{}", ir: ir, description: "Test preview")
        #expect(result.description == "Test preview")
        #expect(result.ir.name == "Test")
    }

    @Test("CompileResult can be created")
    func testCompileResult() {
        let ir = FlexKitIR(name: "Test", root: NodeDescriptor(type: "View"))
        let result = CompileResult(irJSON: "{}", ir: ir, logs: ["OK"])
        #expect(result.logs.count == 1)
    }

    @Test("DevelopResult can be created")
    func testDevelopResult() {
        let req = Requirement(
            originalInput: "test",
            summary: "test",
            componentType: "View",
            features: [],
            style: [:]
        )
        let code = GeneratedCode(
            componentConfig: [:],
            jsonString: "{}",
            description: "test"
        )
        let ir = FlexKitIR(name: "Test", root: NodeDescriptor(type: "View"))
        let compile = CompileResult(irJSON: "{}", ir: ir)
        let preview = PreviewResult(irJSON: "{}", ir: ir, description: "test")
        let result = DevelopResult(
            requirement: req,
            code: code,
            compileResult: compile,
            previewResult: preview,
            feedback: .satisfied
        )
        #expect(result.requirement.componentType == "View")
    }
}

@Suite("AgentWorkflowError Tests")
struct AgentWorkflowErrorTests {
    @Test("Error descriptions are correct")
    func testErrorDescriptions() {
        #expect(AgentWorkflowError.cancelled.errorDescription?.contains("cancelled") == true)
        #expect(AgentWorkflowError.stepFailed("msg").errorDescription?.contains("msg") == true)
        #expect(AgentWorkflowError.compileError("msg").errorDescription?.contains("Compile") == true)
        #expect(AgentWorkflowError.renderError("msg").errorDescription?.contains("Render") == true)
        #expect(AgentWorkflowError.feedbackTimeout.errorDescription?.contains("timeout") == true)
    }
}

@Suite("MockCompilerBridge Tests")
struct MockCompilerBridgeTests {
    @Test("MockCompilerBridge compiles simple config")
    func testCompileSimpleConfig() async throws {
        let bridge = MockCompilerBridge()
        let json = """
        {"type": "Text", "props": {"text": "Hello"}}
        """
        let result = try await bridge.compile(jsonConfig: json)
        #expect(result.ir.name == "Text")
        #expect(result.ir.root.type == "Text")
        #expect(!result.logs.isEmpty)
    }

    @Test("MockCompilerBridge compiles config with children")
    func testCompileWithChildren() async throws {
        let bridge = MockCompilerBridge()
        let json = """
        {
            "type": "Stack",
            "props": {"direction": "vertical"},
            "children": [
                {"type": "Text", "props": {"text": "Hello"}},
                {"type": "Button", "props": {"title": "Click"}}
            ]
        }
        """
        let result = try await bridge.compile(jsonConfig: json)
        #expect(result.ir.root.type == "Stack")
        #expect(result.ir.root.children.count == 2)
    }

    @Test("MockCompilerBridge throws on invalid JSON")
    func testCompileInvalidJSON() async {
        let bridge = MockCompilerBridge()
        do {
            _ = try await bridge.compile(jsonConfig: "not json")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is AgentWorkflowError)
        }
    }
}

@Suite("AgentWorkflow Tests")
struct AgentWorkflowTests {
    @Test("AgentWorkflow can be created")
    func testWorkflowCreation() {
        let workflow = AgentWorkflow()
        #expect(workflow != nil)
    }

    @Test("AgentWorkflow can be created with custom compiler")
    func testWorkflowWithCustomCompiler() {
        let bridge = MockCompilerBridge()
        let workflow = AgentWorkflow(compiler: bridge)
        #expect(workflow != nil)
    }

    @Test("Workflow steps are all defined")
    func testWorkflowSteps() {
        #expect(AgentWorkflow.WorkflowStep.allCases.count == 5)
        #expect(AgentWorkflow.WorkflowStep.understandRequirement.rawValue == 0)
        #expect(AgentWorkflow.WorkflowStep.generateCode.rawValue == 1)
        #expect(AgentWorkflow.WorkflowStep.compileCode.rawValue == 2)
        #expect(AgentWorkflow.WorkflowStep.renderPreview.rawValue == 3)
        #expect(AgentWorkflow.WorkflowStep.waitForFeedback.rawValue == 4)
    }

    @Test("compileCode step works with MockCompilerBridge")
    func testCompileCodeStep() async throws {
        let workflow = AgentWorkflow()
        let code = GeneratedCode(
            componentConfig: ["type": AnyCodable("Text")],
            jsonString: "{\"type\": \"Text\", \"props\": {\"text\": \"Hello\"}}",
            description: "Test"
        )
        let result = try await workflow.compileCode(code: code)
        #expect(result.ir.root.type == "Text")
        #expect(!result.logs.isEmpty)
    }

    @Test("renderPreview step works")
    func testRenderPreviewStep() async throws {
        let workflow = AgentWorkflow()
        let ir = FlexKitIR(
            name: "Test",
            root: NodeDescriptor(type: "Text", props: ["text": .string("Hello")])
        )
        let compileResult = CompileResult(irJSON: "{}", ir: ir)
        let preview = try await workflow.renderPreview(result: compileResult)
        #expect(preview.ir.name == "Test")
        #expect(preview.description.contains("Test"))
    }

    @Test("submitFeedback unblocks waitForFeedback")
    func testSubmitFeedback() async {
        let workflow = AgentWorkflow()

        // Submit feedback after a short delay
        Task {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s
            workflow.submitFeedback(.satisfied)
        }

        let feedback = await workflow.waitForFeedback()
        #expect(feedback == .satisfied)
    }

    @Test("Progress callback is invoked")
    func testProgressCallback() async throws {
        let workflow = AgentWorkflow()
        var steps: [(AgentWorkflow.WorkflowStep, Bool)] = []
        workflow.onProgress = { step, completed in
            steps.append((step, completed))
        }

        let code = GeneratedCode(
            componentConfig: [:],
            jsonString: "{\"type\": \"Text\"}",
            description: "Test"
        )
        _ = try await workflow.compileCode(code: code)

        #expect(steps.count == 2)
        #expect(steps[0].0 == .compileCode)
        #expect(steps[0].1 == false) // started
        #expect(steps[1].0 == .compileCode)
        #expect(steps[1].1 == true) // completed
    }
}
