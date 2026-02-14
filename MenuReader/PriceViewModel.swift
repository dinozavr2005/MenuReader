//
//  PriceViewModel.swift
//  MenuReader
//
//  Расчёты цен ZAR→RUB и сглаживание позиций.
//

import UIKit
import os

private let logger = Logger(subsystem: "com.oh.1.MenuReader", category: "PriceViewModel")

final class PriceViewModel: PriceViewModelProtocol {

    static let shared = PriceViewModel()

    private let smoothingAlpha: CGFloat = 0.28
    private var lastOverlayState: [(zar: Double, rub: Double?, origin: CGPoint)] = []

    private init() {}

    // MARK: - Парсинг цены из текста

    private static let zarPricePatterns: [(name: String, pattern: String)] = [
        ("R число", "R(\\d+[.,]?\\d*)"),
        ("число R", "(\\d+[.,]\\d*)\\s*R"),
        ("ZAR число", "ZAR(\\d+[.,]?\\d*)"),
        ("число RAND", "(\\d+[.,]?\\d*)\\s*RAND"),
    ]

    private static let zarFallbackNumberPattern = "\\b(\\d{1,3}([.,]\\d{2})?)\\b"

    /// Извлекает цену в ZAR из строки. Логирует исходный текст и результат.
    func extractZarPrice(from text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return nil
        }

        for (name, pattern) in Self.zarPricePatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let range = Range(match.range(at: 1), in: text) else { continue }
            var numStr = String(text[range]).replacingOccurrences(of: ",", with: ".")
            if let value = Double(numStr), value > 0, value < 10_000_000 {
                logger.debug("Парсинг: \"\(String(trimmed.prefix(40)))\(trimmed.count > 40 ? "…" : "")\" → шаблон «\(name)» → \(value) ZAR")
                return value
            }
        }
        if let regex = try? NSRegularExpression(pattern: Self.zarFallbackNumberPattern) {
            let nsText = text as NSString
            for m in regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
                guard m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { continue }
                let s = String(text[r]).replacingOccurrences(of: ",", with: ".")
                if let v = Double(s), v >= 1, v < 500_000 {
                    logger.debug("Парсинг: \"\(String(trimmed.prefix(40)))…\" → число «\(s)» → \(v) ZAR")
                    return v
                }
            }
        }
        return nil
    }

    // MARK: - Курс и конвертация ZAR → RUB

    /// Загружает курс и переводит массив сумм в рубли. Логирует курс и каждую конвертацию.
    func convertZarToRub(zarAmounts: [Double]) async -> (rate: Double?, rubs: [Double?]) {
        logger.debug("Запрос курса ZAR → RUB…")
        let rate: Double?
        do {
            rate = try await ExchangeRateService.shared.zarToRubRate()
            if let r = rate {
                logger.debug("Курс: 1 ZAR = \(String(format: "%.4f", r)) RUB")
            } else {
                logger.debug("Курс: не получен (nil)")
            }
        } catch {
            rate = nil
            logger.error("Ошибка курса: \(String(describing: error))")
        }

        let rubs = zarAmounts.map { zar -> Double? in
            guard let r = rate else {
                logger.debug("\(zar) ZAR → (курс недоступен)")
                return nil
            }
            let rub = zar * r
            logger.debug("\(String(format: "%.2f", zar)) ZAR × \(String(format: "%.4f", r)) = \(Int(rub.rounded())) RUB")
            return rub
        }
        return (rate, rubs)
    }

    // MARK: - Сглаживание позиций подписей

    /// Принимает новые детекции (zar, rub, viewRect), сопоставляет со старыми по близости и сглаживает позиции. Логирует сопоставление и lerp.
    func computeSmoothedOverlays(
        items: [(zar: Double, rub: Double?, viewRect: CGRect)],
        pad: CGFloat
    ) -> [(zar: Double, rub: Double?, origin: CGPoint)] {
        /// Центр области цены на фото — подпись в рублях ставится строго на цену.
        func targetOrigin(for item: (zar: Double, rub: Double?, viewRect: CGRect)) -> CGPoint {
            CGPoint(x: item.viewRect.midX, y: item.viewRect.midY)
        }

        let newTargets = items.map { (item: $0, origin: targetOrigin(for: $0)) }

        if newTargets.isEmpty {
            logger.debug("Сглаживание: 0 детекций, сброс состояния")
            lastOverlayState = []
            return []
        }

        typealias Pair = (newIdx: Int, oldIdx: Int, dist: CGFloat)
        var pairs: [Pair] = []
        for (ni, nt) in newTargets.enumerated() {
            for (oi, last) in lastOverlayState.enumerated() {
                let d = hypot(nt.origin.x - last.origin.x, nt.origin.y - last.origin.y)
                pairs.append((ni, oi, d))
            }
        }
        pairs.sort { $0.dist < $1.dist }
        var newToOld: [Int: Int] = [:]
        var usedOld = Set<Int>()
        for p in pairs {
            if newToOld[p.newIdx] == nil, !usedOld.contains(p.oldIdx) {
                newToOld[p.newIdx] = p.oldIdx
                usedOld.insert(p.oldIdx)
            }
        }

        var smoothed: [(zar: Double, rub: Double?, origin: CGPoint)] = []
        logger.debug("Сглаживание: \(newTargets.count) детекций, α=\(self.smoothingAlpha)")
        for (i, nt) in newTargets.enumerated() {
            let origin: CGPoint
            if let o = newToOld[i], o < lastOverlayState.count {
                let prev = lastOverlayState[o].origin
                origin = CGPoint(
                    x: prev.x + (nt.origin.x - prev.x) * smoothingAlpha,
                    y: prev.y + (nt.origin.y - prev.y) * smoothingAlpha
                )
                logger.debug("[\(i)] ZAR \(String(format: "%.2f", nt.item.zar)): старый слот \(o) → итог (\(String(format: "%.1f", origin.x)), \(String(format: "%.1f", origin.y)))")
            } else {
                origin = nt.origin
                logger.debug("[\(i)] ZAR \(String(format: "%.2f", nt.item.zar)): новая подпись (\(String(format: "%.1f", origin.x)), \(String(format: "%.1f", origin.y)))")
            }
            smoothed.append((nt.item.zar, nt.item.rub, origin))
        }
        lastOverlayState = smoothed
        return smoothed
    }

    /// Сброс состояния сглаживания (когда цен в кадре нет).
    func resetOverlayState() {
        if !lastOverlayState.isEmpty {
            logger.debug("Сброс состояния сглаживания")
            lastOverlayState = []
        }
    }
}
