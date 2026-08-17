//
//  ViewState.swift
//  AIIntegrationBlueprint
//
//  BLUEPRINT NOTE:
//  Both AI demos (Core ML and LLM) go through the same four states:
//  idle -> loading -> success/error. Modeling this explicitly as an enum
//  (instead of juggling separate `isLoading` / `errorMessage` booleans and
//  optionals) makes illegal states unrepresentable — the UI can never be
//  "loading AND showing an error" at the same time, because the enum only
//  allows one case to be active.
//
//  Associated values carry the payload for the state that needs it, so the
//  View can `switch` over this single property and know exactly what to render.
//

import Foundation

enum ViewState<Success> {
    case idle
    case loading
    case success(Success)
    case failure(AppError)

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    var successValue: Success? {
        if case .success(let value) = self { return value }
        return nil
    }

    var errorValue: AppError? {
        if case .failure(let error) = self { return error }
        return nil
    }
}

/// A single, user-presentable error type shared across both demos.
///
/// BLUEPRINT NOTE: Wrapping every failure mode (network, decoding, model
/// loading, permissions, etc.) into one `AppError` means the View layer only
/// ever needs to display `error.userMessage` — it never has to know whether
/// the underlying failure came from URLSession, Core ML, or JSON decoding.
enum AppError: Error, Identifiable {
    case network(String)
    case decoding(String)
    case modelLoad(String)
    case invalidInput(String)
    case api(statusCode: Int, message: String)
    case unknown(String)

    var id: String { userMessage }

    /// Human-readable message safe to show directly in the UI.
    var userMessage: String {
        switch self {
        case .network(let message):
            return "Network error: \(message)"
        case .decoding(let message):
            return "Couldn't read the response: \(message)"
        case .modelLoad(let message):
            return "Couldn't load the on-device model: \(message)"
        case .invalidInput(let message):
            return message
        case .api(let statusCode, let message):
            return "API error (\(statusCode)): \(message)"
        case .unknown(let message):
            return "Something went wrong: \(message)"
        }
    }
}
