//
//  DetectedPrice.swift
//  MenuReader
//

import CoreGraphics

/// Одна обнаруженная цена: сумма в ZAR и bbox в нормализованных координатах Vision (0–1, origin снизу слева).
struct DetectedPrice {
    let zar: Double
    let boundingBox: CGRect
}
