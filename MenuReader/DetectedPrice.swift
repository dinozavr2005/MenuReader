//
//  DetectedPrice.swift
//  MenuReader
//

import CoreGraphics

/// Одна обнаруженная цена: сумма в ZAR, bbox и исходная строка (для перевода EN→RU).
struct DetectedPrice {
    let zar: Double
    let boundingBox: CGRect
    /// Распознанная строка с ценой (например "Cappuccino R 45") — для перевода.
    let sourceText: String
}
