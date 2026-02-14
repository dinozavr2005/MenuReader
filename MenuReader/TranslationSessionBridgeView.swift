//
//  TranslationSessionBridgeView.swift
//  MenuReader
//
//  Минимальный SwiftUI-вид с translationTask, чтобы получить TranslationSession для UIKit. EN→RU.
//

import SwiftUI
import Translation

/// SwiftUI-вид, который при появлении получает TranslationSession (EN→RU) и передаёт её в holder.
@available(iOS 18.0, *)
struct TranslationSessionBridgeView: View {

    let holder: AppleTranslationSessionHolder

    /// Конфигурация: с английского (source) на русский (target). Стандартная семантика: source = из какого, target = на какой.
    private static var configuration: TranslationSession.Configuration {
        TranslationSession.Configuration(
            source: Locale.Language(identifier: "en"),
            target: Locale.Language(identifier: "ru")
        )
    }

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .translationTask(Self.configuration) { session in
                holder.setSession(session)
            }
    }
}
