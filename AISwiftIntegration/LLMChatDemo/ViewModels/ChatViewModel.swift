//
//  ChatViewModel.swift
//  AIIntegrationBlueprint
//
//  MVVM: owns the conversation state and orchestrates calls to LLMService.
//  Like ImageClassifierViewModel, this depends on a protocol (`LLMServicing`)
//  rather than the concrete `LLMService`, so previews/tests can inject a
//  fake that returns canned responses instantly with no network or API key.
//

import Foundation
import SwiftUI

@MainActor
final class ChatViewModel: ObservableObject {

    // MARK: - Published state consumed by the View

    @Published private(set) var messages: [ChatMessage] = []
    @Published var draftText: String = ""

    /// Tracks only the in-flight *reply*, not the whole screen — the
    /// message list itself is always visible/scrollable even while a
    /// new reply is loading, which reads better than swapping the whole
    /// screen to a spinner mid-conversation.
    @Published private(set) var replyState: ViewState<Void> = .idle

    var isSending: Bool { replyState.isLoading }

    // MARK: - Dependencies

    private let llmService: LLMServicing

    init(llmService: LLMServicing = LLMService()) {
        self.llmService = llmService
    }

    // MARK: - Intents

    func sendDraft() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        let userMessage = ChatMessage(role: .user, content: trimmed)
        messages.append(userMessage)
        draftText = ""

        Task {
            await requestReply()
        }
    }

    /// Re-sends the conversation as-is, e.g. after tapping "Try Again"
    /// on a failed reply. The failed attempt's user message is still in
    /// `messages`, so we just retry the API call without duplicating it.
    func retry() {
        Task {
            await requestReply()
        }
    }

    private func requestReply() async {
        replyState = .loading
        do {
            // Send the full history so far — the API is stateless per
            // request, so multi-turn context comes entirely from what
            // we send here, not anything the server remembers.
            let reply = try await llmService.sendMessage(history: messages)
            messages.append(reply)
            replyState = .success(())
        } catch let error as AppError {
            replyState = .failure(error)
        } catch {
            replyState = .failure(.unknown(error.localizedDescription))
        }
    }

    func clearConversation() {
        messages.removeAll()
        replyState = .idle
    }
}
