//
//  PriceViewModelProtocol.swift
//  MenuReader
//

import CoreGraphics
import UIKit

/// Протокол для расчёта цен ZAR→RUB и сглаживания позиций подписей. Позволяет подменять реализацию (например, мок в тестах).
protocol PriceViewModelProtocol: AnyObject {

    /// Извлекает цену в ZAR из строки.
    func extractZarPrice(from text: String) -> Double?

    /// Загружает курс и переводит массив сумм в рубли.
    func convertZarToRub(zarAmounts: [Double]) async -> (rate: Double?, rubs: [Double?])

    /// Сопоставляет детекции со старыми по близости и сглаживает позиции подписей.
    func computeSmoothedOverlays(
        items: [(zar: Double, rub: Double?, viewRect: CGRect)],
        pad: CGFloat
    ) -> [(zar: Double, rub: Double?, origin: CGPoint)]

    /// Сброс состояния сглаживания (при пересъёмке).
    func resetOverlayState()
}
