import Testing
import Foundation
@testable import AgentRuntime

@Suite("AgentRuntime Types Tests")
struct AgentRuntimeTypesTests {
    @Test("Message can be created with role and content")
    func testMessageCreation() {
        let message = Message(role: .user, content: "Hello")
        #expect(message.role == .user)
        #expect(message.content == "Hello")
    }

    @Test("Message static constructors work")
    func testMessageStaticConstructors() {
        let system = Message.system("System message")
        #expect(system.role == .system)

        let user = Message.user("User message")
        #expect(user.role == .user)

        let assistant = Message.assistant("Assistant message")
        #expect(assistant.role == .assistant)
    }

    @Test("Requirement can be created")
    func testRequirementCreation() {
        let req = Requirement(
            originalInput: "Add a button",
            summary: "A simple button",
            componentType: "Button",
            features: ["tap action"],
            style: ["color": "blue"]
        )
        #expect(req.componentType == "Button")
        #expect(req.features.count == 1)
    }

    @Test("AnyCodable can encode and decode")
    func testAnyCodable() throws {
        let original: [String: AnyCodable] = [
            "string": AnyCodable("hello"),
            "int": AnyCodable(42),
            "double": AnyCodable(3.14),
            "bool": AnyCodable(true)
        ]

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode([String: AnyCodable].self, from: data)

        #expect(decoded["string"]?.value as? String == "hello")
        #expect(decoded["int"]?.value as? Int == 42)
        #expect(decoded["bool"]?.value as? Bool == true)
    }

    @Test("GeneratedCode can be created")
    func testGeneratedCode() {
        let code = GeneratedCode(
            componentConfig: ["type": AnyCodable("Text")],
            jsonString: "{\"type\": \"Text\"}",
            description: "A text component"
        )
        #expect(code.description == "A text component")
    }

    @Test("ExecutionResult can be created")
    func testExecutionResult() {
        let success = ExecutionResult(success: true, viewId: "123", logs: ["OK"])
        #expect(success.success)
        #expect(success.viewId == "123")

        let failure = ExecutionResult(success: false, errorMessage: "Error")
        #expect(!failure.success)
        #expect(failure.errorMessage == "Error")
    }
}

@Suite("LLMConfig Tests")
struct LLMConfigTests {
    @Test("LLMConfig can be created with defaults")
    func testDefaultConfig() {
        let config = LLMConfig(apiKey: "test-key")
        #expect(config.apiKey == "test-key")
        #expect(config.endpoint == "https://api.openai.com/v1/chat/completions")
        #expect(config.model == "gpt-4o-mini")
        #expect(config.maxTokens == 2048)
    }

    @Test("LLMConfig can be created with custom values")
    func testCustomConfig() {
        let config = LLMConfig(
            apiKey: "custom-key",
            endpoint: "https://custom.api.com/v1/chat",
            model: "gpt-4",
            maxTokens: 4096,
            temperature: 0.5
        )
        #expect(config.endpoint == "https://custom.api.com/v1/chat")
        #expect(config.model == "gpt-4")
        #expect(config.maxTokens == 4096)
        #expect(config.temperature == 0.5)
    }
}

@Suite("AgentRuntime Tests")
struct AgentRuntimeTests {
    @Test("AgentRuntime shared instance exists")
    func testSharedInstance() {
        let runtime = AgentRuntime.shared
        #expect(runtime != nil)
    }

    @Test("AgentRuntime throws when not configured")
    func testNotConfigured() async {
        let runtime = AgentRuntime()
        do {
            _ = try await runtime.understandRequirement("test")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is AgentRuntimeError)
        }
    }

    @Test("AgentRuntime can be configured")
    func testConfigure() {
        let runtime = AgentRuntime()
        runtime.configure(apiKey: "test-key")
        // Should not throw
    }

    @Test("AgentRuntime can be configured with custom endpoint")
    func testConfigureCustomEndpoint() {
        let runtime = AgentRuntime()
        runtime.configure(apiKey: "test-key", endpoint: "https://custom.api.com", model: "custom-model")
        // Should not throw
    }

    @Test("AgentRuntime can be configured with LLMClient")
    func testConfigureWithClient() {
        let runtime = AgentRuntime()
        let config = LLMConfig(apiKey: "test-key")
        let client = LLMClient(config: config)
        runtime.configure(client: client)
        // Should not throw
    }
}

@Suite("AgentRuntimeError Tests")
struct AgentRuntimeErrorTests {
    @Test("Error descriptions are correct")
    func testErrorDescriptions() {
        #expect(AgentRuntimeError.apiError("test").errorDescription?.contains("test") == true)
        #expect(AgentRuntimeError.apiKeyMissing.errorDescription?.contains("API key") == true)
        #expect(AgentRuntimeError.parseError("test").errorDescription?.contains("Parse") == true)
        #expect(AgentRuntimeError.executionError("test").errorDescription?.contains("Execution") == true)
        #expect(AgentRuntimeError.requirementError("test").errorDescription?.contains("Requirement") == true)
        #expect(AgentRuntimeError.networkError("test").errorDescription?.contains("Network") == true)
    }
}
