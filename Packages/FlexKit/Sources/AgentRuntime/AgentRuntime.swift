import Foundation

/// The main agent runtime that orchestrates the AI development workflow.
///
/// Usage:
/// ```swift
/// let runtime = AgentRuntime.shared
/// runtime.configure(apiKey: "your-api-key")
///
/// let requirement = try await runtime.understandRequirement("Add a weather widget")
/// let code = try await runtime.generateCode(requirement: requirement)
/// let result = try await runtime.executeCode(code)
/// ```
public final class AgentRuntime: @unchecked Sendable {
    /// Shared singleton instance.
    public static let shared = AgentRuntime()

    /// The LLM client for API communication.
    private var llmClient: LLMClient?

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The system prompt for requirement understanding.
    private let requirementPrompt = """
    You are a UI/UX analyst. Analyze the user's requirement and extract:
    1. A brief summary (1-2 sentences)
    2. The component type (widget, card, list, page, form, etc.)
    3. Key features to implement (array of strings)
    4. Style preferences (colors, fonts, spacing as key-value pairs)

    Respond with valid JSON in this exact format:
    {
        "summary": "...",
        "componentType": "...",
        "features": ["...", "..."],
        "style": {"key": "value"}
    }
    """

    /// The system prompt for code generation.
    private let codeGenerationPrompt = """
    You are a UI component generator. Generate a JSON configuration for a FlexKit UI component.

    Available component types:
    - View: Container view
    - Text: Text label
    - Button: Tappable button
    - Image: Image display
    - Input: Text input field
    - Stack: Horizontal or vertical layout
    - ScrollView: Scrollable container
    - List: List of items

    Each component has:
    - type: The component type
    - props: Properties (text, color, fontSize, padding, etc.)
    - children: Array of child components (for containers)

    Respond with valid JSON in this format:
    {
        "type": "Stack",
        "props": {"direction": "vertical", "padding": 16},
        "children": [...]
    }
    """

    /// Creates a new agent runtime.
    public init() {}

    /// Configures the agent runtime with an API key.
    ///
    /// - Parameters:
    ///   - apiKey: The OpenAI API key.
    ///   - endpoint: Optional custom endpoint URL.
    ///   - model: Optional model name.
    public func configure(apiKey: String, endpoint: String? = nil, model: String? = nil) {
        lock.lock()
        defer { lock.unlock() }

        var configEndpoint = "https://api.openai.com/v1/chat/completions"
        var configModel = "gpt-4o-mini"

        if let endpoint = endpoint {
            configEndpoint = endpoint
        }
        if let model = model {
            configModel = model
        }

        let config = LLMConfig(
            apiKey: apiKey,
            endpoint: configEndpoint,
            model: configModel
        )
        llmClient = LLMClient(config: config)
    }

    /// Configures the agent runtime with a pre-configured LLM client.
    ///
    /// - Parameter client: The LLM client to use.
    public func configure(client: LLMClient) {
        lock.lock()
        defer { lock.unlock() }
        llmClient = client
    }

    /// Understands a user's requirement using the LLM.
    ///
    /// - Parameter input: The user's natural language input.
    /// - Returns: A parsed `Requirement` object.
    /// - Throws: `AgentRuntimeError` if parsing fails.
    public func understandRequirement(_ input: String) async throws -> Requirement {
        guard let client = llmClient else {
            throw AgentRuntimeError.apiKeyMissing
        }

        let messages: [Message] = [
            .system(requirementPrompt),
            .user(input)
        ]

        let response = try await client.chat(messages: messages)
        return try parseRequirement(from: response, originalInput: input)
    }

    /// Generates code based on a requirement.
    ///
    /// - Parameter requirement: The parsed requirement.
    /// - Returns: The generated component configuration.
    /// - Throws: `AgentRuntimeError` if generation fails.
    public func generateCode(requirement: Requirement) async throws -> GeneratedCode {
        guard let client = llmClient else {
            throw AgentRuntimeError.apiKeyMissing
        }

        let requirementDescription = """
        Component Type: \(requirement.componentType)
        Summary: \(requirement.summary)
        Features: \(requirement.features.joined(separator: ", "))
        Style: \(requirement.style.map { "\($0.key): \($0.value)" }.joined(separator: ", "))
        """

        let messages: [Message] = [
            .system(codeGenerationPrompt),
            .user("Generate a component for:\n\(requirementDescription)")
        ]

        let response = try await client.chat(messages: messages)
        return try parseGeneratedCode(from: response)
    }

    /// Executes generated code and returns the result.
    ///
    /// - Parameter code: The generated component configuration.
    /// - Returns: The execution result.
    /// - Throws: `AgentRuntimeError` if execution fails.
    public func executeCode(_ code: GeneratedCode) async throws -> ExecutionResult {
        // Validate the component configuration
        do {
            let _ = try validateComponentConfig(code.componentConfig)
            let viewId = UUID().uuidString
            return ExecutionResult(
                success: true,
                viewId: viewId,
                logs: ["Component validated successfully", "View ID: \(viewId)"]
            )
        } catch {
            return ExecutionResult(
                success: false,
                errorMessage: error.localizedDescription,
                logs: ["Validation failed: \(error.localizedDescription)"]
            )
        }
    }

    /// Debugs and fixes an error in the generated code.
    ///
    /// - Parameters:
    ///   - error: The error that occurred.
    ///   - code: The code that caused the error.
    /// - Returns: The fixed generated code.
    /// - Throws: `AgentRuntimeError` if fixing fails.
    public func debugAndFix(error: Error, code: GeneratedCode) async throws -> GeneratedCode {
        guard let client = llmClient else {
            throw AgentRuntimeError.apiKeyMissing
        }

        let fixPrompt = """
        The following component configuration has an error:

        Error: \(error.localizedDescription)

        Configuration:
        \(code.jsonString)

        Please fix the error and return the corrected JSON configuration.
        """

        let messages: [Message] = [
            .system(codeGenerationPrompt),
            .user(fixPrompt)
        ]

        let response = try await client.chat(messages: messages)
        return try parseGeneratedCode(from: response)
    }

    // MARK: - Private

    private func parseRequirement(from response: String, originalInput: String) throws -> Requirement {
        // Extract JSON from response (handle markdown code blocks)
        let jsonString = extractJSON(from: response)

        guard let data = jsonString.data(using: .utf8) else {
            throw AgentRuntimeError.parseError("Invalid response encoding")
        }

        struct RequirementResponse: Codable {
            let summary: String
            let componentType: String
            let features: [String]
            let style: [String: String]
        }

        do {
            let parsed = try JSONDecoder().decode(RequirementResponse.self, from: data)
            return Requirement(
                originalInput: originalInput,
                summary: parsed.summary,
                componentType: parsed.componentType,
                features: parsed.features,
                style: parsed.style
            )
        } catch {
            throw AgentRuntimeError.parseError("Failed to parse requirement: \(error.localizedDescription)")
        }
    }

    private func parseGeneratedCode(from response: String) throws -> GeneratedCode {
        let jsonString = extractJSON(from: response)

        guard let data = jsonString.data(using: .utf8) else {
            throw AgentRuntimeError.parseError("Invalid response encoding")
        }

        do {
            let parsed = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let anyCodable = parsed.mapValues { AnyCodable($0) }

            // Extract description from type
            let componentType = parsed["type"] as? String ?? "Unknown"
            let description = "Generated \(componentType) component"

            return GeneratedCode(
                componentConfig: anyCodable,
                jsonString: jsonString,
                description: description
            )
        } catch {
            throw AgentRuntimeError.parseError("Failed to parse generated code: \(error.localizedDescription)")
        }
    }

    private func extractJSON(from response: String) -> String {
        // Handle markdown code blocks
        if response.contains("```json") {
            let parts = response.components(separatedBy: "```json")
            if parts.count > 1 {
                let jsonPart = parts[1].components(separatedBy: "```")[0]
                return jsonPart.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } else if response.contains("```") {
            let parts = response.components(separatedBy: "```")
            if parts.count > 1 {
                let jsonPart = parts[1].components(separatedBy: "```")[0]
                return jsonPart.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return response.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func validateComponentConfig(_ config: [String: AnyCodable]) throws {
        guard let typeValue = config["type"]?.value as? String else {
            throw AgentRuntimeError.executionError("Missing 'type' field in component config")
        }

        let validTypes = ["View", "Text", "Button", "Image", "Input", "Stack", "ScrollView", "List"]
        guard validTypes.contains(typeValue) else {
            throw AgentRuntimeError.executionError("Invalid component type: \(typeValue)")
        }

        // Validate children recursively
        if let childrenValue = config["children"]?.value as? [[String: Any]] {
            for child in childrenValue {
                let childCodable = child.mapValues { AnyCodable($0) }
                try validateComponentConfig(childCodable)
            }
        }
    }
}
