//
//  ImageClassificationService.swift
//  AIIntegrationBlueprint
//
//  ============================================================================
//  PATTERN 1: ON-DEVICE AI WITH CORE ML + VISION
//  ============================================================================
//
//  WHAT THIS DEMONSTRATES
//  -----------------------
//  How to run a pre-trained Core ML model entirely on-device — no network
//  call, no API key, no data leaving the phone. This is the right pattern
//  when you need: low latency, offline support, privacy-sensitive input
//  (photos, camera frames, health data), or you're doing high-frequency
//  inference where a network round trip per call would be too slow/costly.
//
//  HOW IT WORKS
//  ------------
//  1. Apple ships a family of pre-trained models on https://developer.apple.com/machine-learning/models/
//     (MobileNetV2, ResNet50, etc). Download the `.mlmodel` (or `.mlpackage`)
//     file and drag it into your Xcode project. Xcode auto-generates a Swift
//     class for it at build time (here, `MobileNetV2`).
//  2. `VNCoreMLModel` wraps that generated class so the Vision framework can
//     drive it — Vision handles all the image preprocessing (resizing,
//     pixel format conversion, cropping) that the raw Core ML model expects,
//     which is the fiddly part most people get wrong doing it by hand.
//  3. `VNImageRequestHandler` runs the request against a CGImage/CIImage.
//  4. The completion-handler-based Vision API is wrapped in
//     `withCheckedThrowingContinuation` so callers can use clean async/await
//     instead of nested closures.
//
//  ADAPTING THIS FOR YOUR APP
//  ---------------------------
//  - Swap `MobileNetV2` for any other Core ML image classifier — the
//    Vision/async wrapping code below doesn't change.
//  - For models that aren't Vision-compatible (custom input/output shapes,
//    non-image data like tabular or audio data), skip Vision and call the
//    generated Core ML class's `.prediction(input:)` method directly inside
//    a `Task` — same async/await wrapping principle applies.
//  - To run inference on live camera frames instead of a static photo,
//    swap `VNImageRequestHandler(cgImage:)` for one initialized with a
//    `CVPixelBuffer` from an `AVCaptureVideoDataOutput` delegate callback.
//

import CoreImage
import UIKit
import Vision

protocol ImageClassifying {
    func classify(image: UIImage) async throws -> [ClassificationResult]
}

final class ImageClassificationService: ImageClassifying {

    /// How many top predictions to surface to the UI.
    private let maxResults: Int

    /// Lazily-loaded Vision-wrapped Core ML model.
    ///
    /// Loading a Core ML model is relatively expensive (parsing the
    /// compiled model graph), so we do it once and reuse it — never
    /// reconstruct `VNCoreMLModel` per classification call.
    private lazy var visionModel: Result<VNCoreMLModel, AppError> = {
        do {
            // MARK: - Replace `MobileNetV2` with your model's generated class name.
            //
            // After dragging MobileNetV2.mlmodel into the project, Xcode
            // generates a `MobileNetV2` Swift class automatically — no import
            // needed beyond CoreML/Vision. If you rename the model file,
            // the generated class name changes to match.
            let config = MLModelConfiguration()
            let coreMLModel = try MobileNetV2(configuration: config).model
            let wrapped = try VNCoreMLModel(for: coreMLModel)
            return .success(wrapped)
        } catch {
            return .failure(.modelLoad(error.localizedDescription))
        }
    }()

    init(maxResults: Int = 5) {
        self.maxResults = maxResults
    }

    func classify(image: UIImage) async throws -> [ClassificationResult] {
        guard let cgImage = image.cgImage else {
            throw AppError.invalidInput("The selected photo couldn't be read.")
        }

        let model: VNCoreMLModel
        switch visionModel {
        case .success(let loaded):
            model = loaded
        case .failure(let error):
            throw error
        }

        // Vision's request/handler API is completion-handler based.
        // We bridge it to async/await with a checked continuation so the
        // rest of the app never has to think about closures here.
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNCoreMLRequest(model: model) { [maxResults] request, error in
                if let error {
                    continuation.resume(throwing: AppError.unknown(error.localizedDescription))
                    return
                }

                guard let observations = request.results as? [VNClassificationObservation] else {
                    continuation.resume(throwing: AppError.unknown("Unexpected result type from Vision."))
                    return
                }

                let results = observations
                    .prefix(maxResults)
                    .map { ClassificationResult(label: $0.identifier, confidence: $0.confidence) }

                continuation.resume(returning: Array(results))
            }

            // Center-crop rather than squash the image, since that's how
            // MobileNetV2 was trained (square crops of the subject).
            request.imageCropAndScaleOption = .centerCrop

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgImagePropertyOrientation)

            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: AppError.unknown(error.localizedDescription))
            }
        }
    }
}

private extension UIImage {
    /// Vision needs image orientation as a `CGImagePropertyOrientation`,
    /// not UIKit's `UIImage.Orientation` — this bridges the two so photos
    /// taken in portrait/landscape aren't classified sideways.
    var cgImagePropertyOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
