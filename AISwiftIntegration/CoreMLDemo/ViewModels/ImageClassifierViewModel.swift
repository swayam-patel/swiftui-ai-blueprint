//
//  ImageClassifierViewModel.swift
//  AIIntegrationBlueprint
//
//  MVVM: this ViewModel owns all state for the Core ML demo screen and
//  exposes it via @Published properties. The View (ImageClassifierView)
//  only ever reads state and forwards user actions — it contains no
//  business logic and never talks to Vision/CoreML directly.
//
//  The ViewModel depends on `ImageClassifying` (a protocol), not the
//  concrete `ImageClassificationService` — this makes it trivial to inject
//  a fake in unit tests or SwiftUI previews without touching Core ML at all.
//

import PhotosUI
import SwiftUI

@MainActor
final class ImageClassifierViewModel: ObservableObject {

    // MARK: - Published state consumed by the View

    /// The photo the user picked, already decoded and ready to display/classify.
    @Published private(set) var selectedImage: UIImage?

    /// Drives the PhotosPicker binding.
    @Published var photoPickerItem: PhotosPickerItem? {
        didSet { handlePickerSelection() }
    }

    /// Single source of truth for loading/success/error UI.
    @Published private(set) var state: ViewState<[ClassificationResult]> = .idle

    // MARK: - Dependencies

    private let classificationService: ImageClassifying

    /// Dependency injection via initializer — enables swapping in a mock
    /// service for previews/tests, e.g.:
    /// `ImageClassifierViewModel(classificationService: MockClassificationService())`
    init(classificationService: ImageClassifying = ImageClassificationService()) {
        self.classificationService = classificationService
    }

    // MARK: - Intents (user-triggered actions)

    private func handlePickerSelection() {
        guard let photoPickerItem else { return }

        Task {
            await loadAndClassify(from: photoPickerItem)
        }
    }

    /// Loads image data from the picker item, then runs classification.
    /// Two separate `await` points — loading transferable data, then
    /// running inference — both surface into the same `state` machine.
    private func loadAndClassify(from item: PhotosPickerItem) async {
        state = .loading
        selectedImage = nil

        do {
            guard
                let data = try await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data)
            else {
                state = .failure(.invalidInput("Couldn't load that photo. Try a different one."))
                return
            }

            selectedImage = image

            let results = try await classificationService.classify(image: image)
            state = .success(results)
        } catch let error as AppError {
            state = .failure(error)
        } catch {
            state = .failure(.unknown(error.localizedDescription))
        }
    }

    /// Re-runs classification on the currently selected image, e.g. after
    /// the user taps "Try Again" on an error banner.
    func retry() {
        guard let selectedImage else { return }
        Task {
            state = .loading
            do {
                let results = try await classificationService.classify(image: selectedImage)
                state = .success(results)
            } catch let error as AppError {
                state = .failure(error)
            } catch {
                state = .failure(.unknown(error.localizedDescription))
            }
        }
    }

    func reset() {
        selectedImage = nil
        photoPickerItem = nil
        state = .idle
    }
}
