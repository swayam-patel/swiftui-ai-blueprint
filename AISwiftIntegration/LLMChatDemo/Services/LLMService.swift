//
//  LLMService.swift
//  AIIntegrationBlueprint
//
//  ============================================================================
//  PATTERN 2: CLOUD AI VIA LLM API (Claude / OpenAI)
//  ============================================================================
//
//  WHAT THIS DEMONSTRATES
//  -----------------------
//  How to call a hosted LLM's chat completion endpoint from Swift using
//  modern async/await — no third-party SDK, just URLSession. This is the
//  right pattern when you need general reasoning/knowledge, don't need to
//  ship model weights, and can tolerate a network round trip.
//
//  HOW IT WORKS
//  ------------
//  1. Build a `URLRequest` with the provider's expected headers/JSON body.
//  2. `URLSession.shared.data(for:)` is the async/await-native replacement
//     for the old completion-handler `dataTask(with:completionHandler:)` —
//     no wrapping needed, it's built into Foundation.
//  3. Decode the JSON response into private Codable DTOs, then map that
//     into the app's own `ChatMessage` domain model (see the note in
//     ChatMessage.swift about why that mapping step matters).
//  4. Every failure path (bad status code, malformed JSON, no network)
//     is normalized into `AppError` so the ViewModel/View layer has one
//     consistent error type to deal with, same as the Core ML demo.
//
//  ADAPTING THIS FOR YOUR APP
//  ---------------------------
//  - To switch providers, flip `APIConfig.activeProvider` — this file
//    routes to the right request builder/parser for you.
//  - To support streaming responses (tokens appearing as they're
//    generated), replace `URLSession.shared.data(for:)` with
//    `URLSession.shared.bytes(for:)`, which returns an `AsyncSequence`
//    of bytes you can parse incrementally as Server-Sent Events. The
//    request-building code below stays the same; only how you consume
//    the response body changes.
//  - To add conversation memory beyond what's in `ChatViewModel.messages`,
//    persist `[ChatMessage]` to disk (e.g. SwiftData) and reload it into
//    the ViewModel on launch.
//

import Foundation

protocol LLMServicing {
    /// Sends the full conversation history and returns the assistant's next reply.
    /// Taking the whole history (not just the latest message) is what gives
    /// the model multi-turn context — most chat APIs are stateless per-request.
    func sendMessage(history: [ChatMessage]) async throws -> ChatMessage
}

final class LLMService: LLMServicing {

    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder()
    }

    func sendMessage(history: [ChatMessage]) async throws -> ChatMessage {
        switch APIConfig.activeProvider {
        case .anthropic:
            return try await sendToAnthropic(history: history)
        case .openAI:
            return try await sendToOpenAI(history: history)
        case .gemini:
            return try await sendToGemini(history: history)
        }
    }

    // MARK: - Anthropic (Claude) Messages API

    private func sendToAnthropic(history: [ChatMessage]) async throws -> ChatMessage {
        let apiKey = try APIConfig.apiKey(for: .anthropic)

        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw AppError.unknown("Invalid Anthropic endpoint URL.")
        }

        let requestBody = AnthropicRequest(
            model: APIConfig.anthropicModel,
            maxTokens: 1024,
            messages: history.map {
                AnthropicRequest.Message(role: $0.role == .user ? "user" : "assistant", content: $0.content)
            }
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await performRequest(request)

        try validate(response: response, data: data)

        do {
            let decoded = try decoder.decode(AnthropicResponse.self, from: data)
            let text = decoded.content.map(\.text).joined()
            return ChatMessage(role: .assistant, content: text)
        } catch {
            throw AppError.decoding(error.localizedDescription)
        }
    }

    // Anthropic Messages API wire format — kept private to this file so
    // the rest of the app never depends on Anthropic's exact JSON shape.
    private struct AnthropicRequest: Encodable {
        let model: String
        let maxTokens: Int
        let messages: [Message]

        enum CodingKeys: String, CodingKey {
            case model, messages
            case maxTokens = "max_tokens"
        }

        struct Message: Encodable {
            let role: String
            let content: String
        }
    }

    private struct AnthropicResponse: Decodable {
        let content: [ContentBlock]

        struct ContentBlock: Decodable {
            let text: String
        }
    }

    // MARK: - OpenAI Chat Completions API

    private func sendToOpenAI(history: [ChatMessage]) async throws -> ChatMessage {
        let apiKey = try APIConfig.apiKey(for: .openAI)

        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw AppError.unknown("Invalid OpenAI endpoint URL.")
        }

        let requestBody = OpenAIRequest(
            model: APIConfig.openAIModel,
            messages: history.map {
                OpenAIRequest.Message(role: $0.role == .user ? "user" : "assistant", content: $0.content)
            }
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await performRequest(request)

        try validate(response: response, data: data)

        do {
            let decoded = try decoder.decode(OpenAIResponse.self, from: data)
            let text = decoded.choices.first?.message.content ?? ""
            return ChatMessage(role: .assistant, content: text)
        } catch {
            throw AppError.decoding(error.localizedDescription)
        }
    }

    private struct OpenAIRequest: Encodable {
        let model: String
        let messages: [Message]

        struct Message: Encodable {
            let role: String
            let content: String
        }
    }

    private struct OpenAIResponse: Decodable {
        let choices: [Choice]

        struct Choice: Decodable {
            let message: Message
        }

        struct Message: Decodable {
            let content: String
        }
    }
    
    // MARK: - Google Gemini (generateContent API)
        //
        // Gemini's request shape differs from Anthropic/OpenAI in two notable
        // ways worth calling out since they're easy to trip on:
        //   1. The API key is passed as a URL query parameter, not a header.
        //   2. The assistant's role is called "model", not "assistant".
     
        private func sendToGemini(history: [ChatMessage]) async throws -> ChatMessage {
            let apiKey = try APIConfig.apiKey(for: .gemini)
     
            guard var components = URLComponents(
                string: "https://generativelanguage.googleapis.com/v1beta/models/\(APIConfig.geminiModel):generateContent"
            ) else {
                throw AppError.unknown("Invalid Gemini endpoint URL.")
            }
            components.queryItems = [URLQueryItem(name: "key", value: apiKey)]
     
            guard let url = components.url else {
                throw AppError.unknown("Invalid Gemini endpoint URL.")
            }
     
            let requestBody = GeminiRequest(
                contents: history.map {
                    GeminiRequest.Content(
                        role: $0.role == .user ? "user" : "model",
                        parts: [GeminiRequest.Part(text: $0.content)]
                    )
                }
            )
     
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(requestBody)
     
            let (data, response) = try await performRequest(request)
     
            try validate(response: response, data: data)
     
            do {
                let decoded = try decoder.decode(GeminiResponse.self, from: data)
                let text = decoded.candidates.first?.content.parts.map(\.text).joined() ?? ""
                return ChatMessage(role: .assistant, content: text)
            } catch {
                throw AppError.decoding(error.localizedDescription)
            }
        }
     
        private struct GeminiRequest: Encodable {
            let contents: [Content]
     
            struct Content: Encodable {
                let role: String
                let parts: [Part]
            }
     
            struct Part: Encodable {
                let text: String
            }
        }
     
        private struct GeminiResponse: Decodable {
            let candidates: [Candidate]
     
            struct Candidate: Decodable {
                let content: Content
            }
     
            struct Content: Decodable {
                let parts: [Part]
            }
     
            struct Part: Decodable {
                let text: String
            }
        }

    // MARK: - Shared networking helpers

    private func performRequest(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            // `URLSession.data(for:)` is the async/await-native call —
            // it suspends the calling Task instead of blocking a thread
            // or requiring a completion-handler callback.
            return try await session.data(for: request)
        } catch {
            throw AppError.network(error.localizedDescription)
        }
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.unknown("Received a non-HTTP response.")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            // Try to surface the provider's own error message if present,
            // otherwise fall back to the raw body / status code.
            let message = String(data: data, encoding: .utf8) ?? "No response body."
            throw AppError.api(statusCode: httpResponse.statusCode, message: message)
        }
    }
}
