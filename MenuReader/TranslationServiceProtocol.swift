//
//  TranslationServiceProtocol.swift
//  MenuReader
//
//  Протокол сервиса перевода текста. Реализации: Apple Translation, Google Cloud API, ML Kit.
//

import Foundation

/// Сервис перевода строк. Возвращает массив переводов в том же порядке; при ошибке для строки — исходный текст.
protocol TranslationServiceProtocol: Sendable {

    /// Переводит массив строк на целевой язык. sourceLanguage: nil = автоопределение.
    func translate(
        texts: [String],
        sourceLanguage: String?,
        targetLanguage: String
    ) async -> [String]
}
