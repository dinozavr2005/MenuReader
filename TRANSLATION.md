# Перевод текста меню

Распознанный текст строк с ценами переводится с английского на русский и показывается над ценой в рублях.

## Какая технология используется сейчас

**Apple Translation** (iOS 18+) — нативный фреймворк Apple.

- **Бесплатно**, без регистрации и API key.
- **Только EN → RU** (английский → русский), как вы и просили.
- Работает на устройстве (в т.ч. офлайн после загрузки модели).
- В проекте поддержка только iOS 18+, отдельная заглушка для старых версий не используется.

Реализация: `AppleTranslationService` + SwiftUI-мост `TranslationSessionBridgeView` (сессия перевода получается через `.translationTask`).

## Важно про Apple Translation

- Требуется **реальное устройство с iOS 18+** — в симуляторе перевод может не работать.
- Сессия привязана к SwiftUI-виду: в проекте добавлен невидимый вид в окне, чтобы получить `TranslationSession` и вызывать `session.translate(batch:)` из UIKit.

## Альтернативы (если понадобятся другие языки)

- **Google Cloud Translation API** — `GoogleCloudTranslationService`: нужен API key и интернет.
- **ML Kit Translate** (CocoaPods): офлайн, бесплатно, много языков; нужна отдельная реализация `TranslationServiceProtocol`.

Подробнее о протоколе и смене реализации — в конце файла.

## Протокол и замена реализации

Все сервисы перевода соответствуют `TranslationServiceProtocol`:

```swift
func translate(
    texts: [String],
    sourceLanguage: String?,  // nil или "en"
    targetLanguage: String
) async -> [String]
```

Сервис задаётся в `SceneDelegate.injectViewModel()`: всегда используется `AppleTranslationService`.
