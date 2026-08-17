//
//  ImageClassifierView.swift
//  AIIntegrationBlueprint
//
//  Pure presentation layer for Pattern 1 (Core ML). This View has zero
//  knowledge of Vision, CoreML, or how classification works — it only
//  reads `viewModel.state` and renders the corresponding UI, and forwards
//  the user's photo pick to the ViewModel via the `photoPickerItem` binding.
//

import PhotosUI
import SwiftUI

struct ImageClassifierView: View {
    @StateObject private var viewModel: ImageClassifierViewModel

    /// Accepts an injected ViewModel so previews/tests can pass a mock
    /// (see Shared/Mocks/MockServices.swift) instead of the real Core ML
    /// service. Defaults to the production ViewModel for normal app use.
    @MainActor
    init(viewModel: ImageClassifierViewModel? = nil) {
        // Uses the passed mock, or safely builds the default on the MainActor
        _viewModel = StateObject(wrappedValue: viewModel ?? ImageClassifierViewModel())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header

                photoPicker

                if let image = viewModel.selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 4)
                        .padding(.horizontal)
                }

                stateContent
            }
            .padding(.bottom, 32)
        }
        .navigationTitle("On-Device: Core ML")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Runs entirely on-device", systemImage: "iphone.gen3")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)
            Text("No network call. No API key. Your photo never leaves this device.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
    }

    private var photoPicker: some View {
        PhotosPicker(
            selection: $viewModel.photoPickerItem,
            matching: .images,
            photoLibrary: .shared()
        ) {
            Label(
                viewModel.selectedImage == nil ? "Choose a Photo" : "Choose a Different Photo",
                systemImage: "photo.badge.plus"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .padding(.horizontal)
    }

    @ViewBuilder
    private var stateContent: some View {
        switch viewModel.state {
        case .idle:
            EmptyView()

        case .loading:
            LoadingView(message: "Classifying on-device…")

        case .failure(let error):
            ErrorBanner(error: error) {
                viewModel.retry()
            }

        case .success(let results):
            resultsList(results)
        }
    }

    private func resultsList(_ results: [ClassificationResult]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Predictions")
                .font(.headline)
                .padding(.horizontal)

            VStack(spacing: 0) {
                ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                    HStack {
                        Text(result.label.capitalized)
                            .font(.body)
                        Spacer()
                        Text(result.confidencePercentString)
                            .font(.body.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal)

                    if index < results.count - 1 {
                        Divider().padding(.leading)
                    }
                }
            }
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
        }
    }
}

#Preview("Success State") {
    NavigationStack {
        ImageClassifierView(
            viewModel: ImageClassifierViewModel(classificationService: MockImageClassificationService())
        )
    }
}

#Preview("Error State") {
    NavigationStack {
        ImageClassifierView(
            viewModel: ImageClassifierViewModel(classificationService: FailingImageClassificationService())
        )
    }
}
