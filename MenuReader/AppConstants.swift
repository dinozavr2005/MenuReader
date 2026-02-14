//
//  AppConstants.swift
//  MenuReader
//

import CoreGraphics

enum AppConstants {

    enum Capture {
        /// Максимум подписей цен на одном фото.
        static let maxPriceLabels = 20
        /// Отступ рамки зоны съёмки от боковых краёв экрана (pt).
        static let frameInset: CGFloat = 20
        /// Отступ рамки зоны съёмки сверху (pt) — расстояние от верха до квадратика.
        static let frameTopInset: CGFloat = 80
        /// Таймаут запроса курса ZAR→RUB (сек).
        static let exchangeRateTimeoutSeconds: UInt64 = 15
        /// Таймаут перевода текстов (сек).
        static let translationTimeoutSeconds: UInt64 = 12
    }

    enum UI {
        static let captureButtonSize = CGSize(width: 120, height: 64)
        static let retakeButtonMinWidth: CGFloat = 180
        static let retakeButtonHeight: CGFloat = 48
        static let bottomPadding: CGFloat = 24
        static let hintToButtonSpacing: CGFloat = 16
        /// Отступ сглаживания позиций подписей (pad в computeSmoothedOverlays).
        static let labelPadding: CGFloat = 4
        /// Горизонтальный/вертикальный отступ текста внутри подписи цены (pt).
        static let priceLabelContentInsets = (width: CGFloat(12), height: CGFloat(8))
    }
}
