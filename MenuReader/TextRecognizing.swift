//
//  TextRecognizing.swift
//  MenuReader
//
//  Протокол распознавания текста и извлечения цен. Позволяет подменять реализацию в тестах.
//

import UIKit

protocol TextRecognizing: AnyObject {

    func recognizePrices(
        in image: UIImage,
        extractPrice: @escaping (String) -> Double?,
        maxCount: Int
    ) async throws -> [DetectedPrice]
}
