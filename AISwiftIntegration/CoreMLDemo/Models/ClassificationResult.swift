//
//  ClassificationResult.swift
//  AIIntegrationBlueprint
//
//  Plain data model for a single classification returned by Vision/Core ML.
//  Kept separate from the Vision/CoreML types (VNClassificationObservation)
//  so the ViewModel and View never import Vision directly — only the
//  Service layer talks to the framework. This is the same "don't leak
//  framework types past their boundary" principle used for the LLM demo's
//  networking types.
//

import Foundation

struct ClassificationResult: Identifiable, Equatable {
    let id = UUID()
    /// e.g. "golden retriever"
    let label: String
    /// 0.0 - 1.0
    let confidence: Float

    var confidencePercentString: String {
        String(format: "%.1f%%", confidence * 100)
    }
}
