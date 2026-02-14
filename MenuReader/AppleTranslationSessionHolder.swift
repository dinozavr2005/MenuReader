//
//  AppleTranslationSessionHolder.swift
//  MenuReader
//
//  Держит TranslationSession, полученную из SwiftUI .translationTask. Используется только на iOS 18+.
//

import Foundation
import Translation

/// Хранит сессию перевода Apple. Заполняется из SwiftUI-моста при появлении экрана.
final class AppleTranslationSessionHolder {

    /// Сессия перевода; nil до появления SwiftUI-вида с translationTask.
    private(set) var session: TranslationSession?

    /// Вызывается один раз при первой установке сессии — можно запустить прогрев (загрузку моделей) в фоне.
    var onSessionReady: (() -> Void)?

    func setSession(_ session: TranslationSession) {
        self.session = session
        onSessionReady?()
        onSessionReady = nil
    }
}
