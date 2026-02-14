//
//  AppleTranslationService.swift
//  MenuReader
//
//  Перевод через нативный Apple Translation (iOS 18+). Бесплатно, без регистрации, только EN→RU.
//

import Foundation
import Translation

/// Сервис перевода на базе Apple Translation framework (iOS 18+). Использует сессию из SwiftUI-моста.
@available(iOS 18.0, *)
final class AppleTranslationService: TranslationServiceProtocol, @unchecked Sendable {

    private let holder: AppleTranslationSessionHolder

    private var warmedUp = false

    init(holder: AppleTranslationSessionHolder) {
        self.holder = holder
    }

    /// Один раз в фоне выполняет минимальный перевод, чтобы запустить загрузку моделей EN↔RU.
    func warmUpInBackground() {
        guard !warmedUp else { return }
        warmedUp = true
        Task.detached(priority: .utility) { [weak self] in
            _ = await self?.translate(texts: ["Menu"], sourceLanguage: "en", targetLanguage: "ru")
        }
    }

    func translate(
        texts: [String],
        sourceLanguage: String?,
        targetLanguage: String
    ) async -> [String] {
        guard !texts.isEmpty, let session = holder.session else {
            return texts
        }

        let requests: [TranslationSession.Request] = texts.enumerated().map { index, text in
            TranslationSession.Request(sourceText: text, clientIdentifier: "\(index)")
        }

        var results: [Int: String] = [:]
        do {
            for try await response in session.translate(batch: requests) {
                guard let idStr = response.clientIdentifier, let index = Int(idStr) else { continue }
                results[index] = response.targetText
            }
        } catch {
            return texts
        }

        return (0..<texts.count).map { results[$0] ?? texts[$0] }
    }
}
