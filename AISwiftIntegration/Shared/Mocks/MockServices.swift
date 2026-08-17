//
//  MockServices.swift
//  AIIntegrationBlueprint
//
//  BLUEPRINT NOTE:
//  Both ViewModels depend on protocols (`ImageClassifying`, `LLMServicing`),
//  not concrete types. That's what makes these mocks possible: SwiftUI
//  previews and XCTest can inject them instead of the real Vision/CoreML or
//  networking code, so you can iterate on UI or write fast, deterministic
//  tests with no camera roll access, no API key, and no network call.
//
//  Example usage in a preview:
//
//      #Preview {
//          ImageClassifierView(
//              viewModel: ImageClassifierViewModel(
//                  classificationService: MockImageClassificationService()
//              )
//          )
//      }
//
//  (Note: the Views in this blueprint use `@StateObject private var viewModel
//  = ...` for simplicity, so to preview with a mock you'd add an initializer
//  parameter to the View the same way the ViewModel accepts one — a small,
//  optional refactor left for you to make in your own app.)
//

import Foundation
import UIKit

/// Always succeeds instantly with canned results — good for previewing the
/// "success" UI state without touching Core ML.
struct MockImageClassificationService: ImageClassifying {
    var resultsToReturn: [ClassificationResult] = [
        ClassificationResult(label: "golden retriever", confidence: 0.94),
        ClassificationResult(label: "Labrador retriever", confidence: 0.04),
        ClassificationResult(label: "tennis ball", confidence: 0.01),
    ]

    func classify(image: UIImage) async throws -> [ClassificationResult] {
        try await Task.sleep(nanoseconds: 300_000_000) // simulate inference time
        return resultsToReturn
    }
}

/// Always fails — good for previewing/testing the error + retry UI.
struct FailingImageClassificationService: ImageClassifying {
    func classify(image: UIImage) async throws -> [ClassificationResult] {
        throw AppError.modelLoad("Simulated failure for preview/testing.")
    }
}

/// Echoes the user's last message back with a canned prefix — good for
/// previewing chat UI and testing multi-turn flow without hitting a real API.
struct MockLLMService: LLMServicing {
    func sendMessage(history: [ChatMessage]) async throws -> ChatMessage {
        try await Task.sleep(nanoseconds: 500_000_000) // simulate network latency
        let lastUserMessage = history.last(where: { $0.role == .user })?.content ?? ""
        return ChatMessage(role: .assistant, content: "Mock reply to: \"\(lastUserMessage)\"")
    }
}

/// Always fails — good for previewing/testing the error + retry UI.
struct FailingLLMService: LLMServicing {
    func sendMessage(history: [ChatMessage]) async throws -> ChatMessage {
        throw AppError.api(statusCode: 401, message: "Simulated auth failure for preview/testing.")
    }
}
