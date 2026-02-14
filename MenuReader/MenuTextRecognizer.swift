//
//  MenuTextRecognizer.swift
//  MenuReader
//
//  Распознавание текста на изображении и извлечение цен (ZAR) через переданный парсер.
//

import UIKit
import Vision
import ImageIO

final class MenuTextRecognizer: TextRecognizing {

    private let visionQueue = DispatchQueue(label: "vision.process")

    /// Распознаёт текст на изображении и возвращает до maxCount цен в формате DetectedPrice.
    /// extractPrice вызывается для каждой найденной строки; если возвращает положительное число, оно считается ценой в ZAR.
    func recognizePrices(
        in image: UIImage,
        extractPrice: @escaping (String) -> Double?,
        maxCount: Int
    ) async throws -> [DetectedPrice] {
        try await withCheckedThrowingContinuation { continuation in
            visionQueue.async { [weak self] in
                guard let self else { return }
                guard let cgImage = image.cgImage else {
                    continuation.resume(returning: [])
                    return
                }
                let orientation = Self.imageOrientationToCGImagePropertyOrientation(image.imageOrientation)
                let request = VNRecognizeTextRequest { request, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let results = request.results as? [VNRecognizedTextObservation] else {
                        continuation.resume(returning: [])
                        return
                    }
                    var detected: [DetectedPrice] = []
                    for obs in results {
                        guard let str = obs.topCandidates(1).first?.string,
                              let zar = extractPrice(str), zar > 0 else { continue }
                        detected.append(DetectedPrice(zar: zar, boundingBox: obs.boundingBox, sourceText: str))
                    }
                    let limited = Array(detected.prefix(maxCount))
                    continuation.resume(returning: limited)
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = false
                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func imageOrientationToCGImagePropertyOrientation(_ o: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch o {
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
