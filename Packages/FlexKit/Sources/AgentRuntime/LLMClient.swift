import Foundation
import Alamofire

/// Configuration for the LLM client.
public struct LLMConfig: Sendable {
    /// The API key for authentication.
    public let apiKey: String

    /// The API endpoint URL.
    public let endpoint: String

    /// The model name to use.
    public let model: String

    /// Maximum tokens for the response.
    public let maxTokens: Int

    /// Temperature for response generation (0.0 - 2.0).
    public let temperature: Double

    /// Creates a new LLM configuration.
    public init(
        apiKey: String,
        endpoint: String = "https://api.openai.com/v1/chat/completions",
        model: String = "gpt-4o-mini",
        maxTokens: Int = 2048,
        temperature: Double = 0.7
    ) {
        self.apiKey = apiKey
        self.endpoint = endpoint
        self.model = model
        self.maxTokens = maxTokens
        self.temperature = temperature
    }
}

/// A client for communicating with LLM APIs (OpenAI-compatible).
public final class LLMClient: @unchecked Sendable {
    /// The configuration for this client.
    private let config: LLMConfig

    /// The URL session for network requests.
    private let session: Session

    /// Creates a new LLM client.
    public init(config: LLMConfig) {
        self.config = config
        self.session = Session()
    }

    /// Sends a chat completion request to the LLM.
    ///
    /// - Parameter messages: The conversation messages.
    /// - Returns: The assistant's response content.
    /// - Throws: `AgentRuntimeError` if the request fails.
    public func chat(messages: [Message]) async throws -> String {
        let requestBody = try buildRequestBody(messages: messages)
        let request = buildRequest(body: requestBody)

        return try await withCheckedThrowingContinuation { continuation in
            session.request(request)
                .validate()
                .responseDecodable(of: ChatCompletionResponse.self) { response in
                    switch response.result {
                    case .success(let completion):
                        if let content = completion.choices.first?.message.content {
                            continuation.resume(returning: content)
                        } else {
                            continuation.resume(throwing: AgentRuntimeError.apiError("Empty response from LLM"))
                        }
                    case .failure(let error):
                        if let data = response.data,
                           let errorBody = String(data: data, encoding: .utf8) {
                            continuation.resume(throwing: AgentRuntimeError.apiError(errorBody))
                        } else {
                            continuation.resume(throwing: AgentRuntimeError.networkError(error.localizedDescription))
                        }
                    }
                }
        }
    }

    /// Sends a chat completion request and returns the raw JSON response.
    ///
    /// - Parameter messages: The conversation messages.
    /// - Returns: The raw response string.
    /// - Throws: `AgentRuntimeError` if the request fails.
    public func chatRaw(messages: [Message]) async throws -> String {
        let requestBody = try buildRequestBody(messages: messages)
        let request = buildRequest(body: requestBody)

        return try await withCheckedThrowingContinuation { continuation in
            session.request(request)
                .validate()
                .responseString { response in
                    switch response.result {
                    case .success(let value):
                        continuation.resume(returning: value)
                    case .failure(let error):
                        if let data = response.data,
                           let errorBody = String(data: data, encoding: .utf8) {
                            continuation.resume(throwing: AgentRuntimeError.apiError(errorBody))
                        } else {
                            continuation.resume(throwing: AgentRuntimeError.networkError(error.localizedDescription))
                        }
                    }
                }
        }
    }

    // MARK: - Private

    private func buildRequestBody(messages: [Message]) throws -> Data {
        let apiMessages = messages.map { APIMessage(role: $0.role.rawValue, content: $0.content) }
        let body = ChatCompletionRequest(
            model: config.model,
            messages: apiMessages,
            maxTokens: config.maxTokens,
            temperature: config.temperature
        )
        return try JSONEncoder().encode(body)
    }

    private func buildRequest(body: Data) -> URLRequest {
        var request = URLRequest(url: URL(string: config.endpoint)!)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        return request
    }
}

// MARK: - API Models

private struct ChatCompletionRequest: Codable {
    let model: String
    let messages: [APIMessage]
    let maxTokens: Int
    let temperature: Double

    enum CodingKeys: String, CodingKey {
        case model, messages, temperature
        case maxTokens = "max_tokens"
    }
}

private struct APIMessage: Codable {
    let role: String
    let content: String
}

private struct ChatCompletionResponse: Codable {
    let choices: [Choice]

    struct Choice: Codable {
        let message: ResponseMessage
    }

    struct ResponseMessage: Codable {
        let content: String?
    }
}
