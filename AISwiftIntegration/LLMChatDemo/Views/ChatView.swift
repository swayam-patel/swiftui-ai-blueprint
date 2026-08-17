//
//  ChatView.swift
//  AIIntegrationBlueprint
//
//  Pure presentation layer for Pattern 2 (LLM API). No networking code
//  lives here — the View reads `viewModel.messages` / `viewModel.replyState`
//  and forwards the "send" action to the ViewModel.
//

import SwiftUI

struct ChatView: View {
    @StateObject private var viewModel: ChatViewModel
    @FocusState private var inputFocused: Bool

    /// Default init: SwiftUI evaluates the `StateObject` closure lazily on the
    /// MainActor, so the `@MainActor`-isolated `ChatViewModel.init()` is safe.
    init() {
        _viewModel = StateObject(wrappedValue: ChatViewModel())
    }

    /// Injection init — lets previews/tests pass a mock ViewModel
    /// (see Shared/Mocks/MockServices.swift) without real network calls.
    init(viewModel: ChatViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            messageList

            if let error = viewModel.replyState.errorValue {
                ErrorBanner(error: error) {
                    viewModel.retry()
                }
                .padding(.vertical, 8)
            }

            inputBar
        }
        .navigationTitle("Cloud: LLM API")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    viewModel.clearConversation()
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(viewModel.messages.isEmpty)
            }
        }
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Calls a hosted LLM API", systemImage: "cloud")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.blue)
            Text("Each message is sent over the network with the full conversation history.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if viewModel.messages.isEmpty {
                        emptyState
                    }

                    ForEach(viewModel.messages) { message in
                        ChatBubble(message: message)
                            .id(message.id)
                    }

                    if viewModel.isSending {
                        HStack {
                            ProgressView()
                            Text("Thinking…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.horizontal)
            }
            .onChange(of: viewModel.messages.count) {
                if let lastID = viewModel.messages.last?.id {
                    withAnimation {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("Say hello to start the conversation")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Message", text: $viewModel.draftText, axis: .vertical)
                .textFieldStyle(.plain)
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .lineLimit(1...5)
                .focused($inputFocused)
                .onSubmit(sendIfPossible)

            Button(action: sendIfPossible) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
            }
            .disabled(viewModel.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSending)
        }
        .padding()
        .background(.bar)
    }

    private func sendIfPossible() {
        viewModel.sendDraft()
    }
}

/// A single chat bubble. Kept as a tiny private subview so `ChatView`'s
/// body stays readable — a common SwiftUI decomposition pattern that has
/// nothing to do with MVVM (it's a View detail, not state).
private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }

            Text(message.content)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(message.role == .user ? Color.accentColor : Color(.secondarySystemBackground))
                .foregroundStyle(message.role == .user ? .white : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 18))

            if message.role == .assistant { Spacer(minLength: 40) }
        }
    }
}

#Preview("With Mock Replies") {
    NavigationStack {
        ChatView(viewModel: ChatViewModel(llmService: MockLLMService()))
    }
}
