//
//  TranslationStatusIndicator.swift
//  MenuReader
//
//  Индикатор загрузки моделей перевода EN↔RU. Опрашивает LanguageAvailability и обновляет лейбл.
//

import UIKit
import Translation

/// Индикатор в углу экрана: симулирует 0…95%, при установке моделей показывает 100% и скрывается.
final class TranslationStatusIndicator {

    let statusLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.font = .systemFont(ofSize: 12, weight: .medium)
        l.textColor = .white
        l.textAlignment = .right
        l.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        l.layer.cornerRadius = 6
        l.clipsToBounds = true
        l.numberOfLines = 1
        return l
    }()

    private var pollingTask: Task<Void, Never>?

    func startPolling() {
        pollingTask?.cancel()
        statusLabel.text = "Перевод: 0%"
        statusLabel.isHidden = false
        statusLabel.alpha = 1

        let en = Locale.Language(identifier: "en")
        let ru = Locale.Language(identifier: "ru")
        var simulatedPercent = 0
        pollingTask = Task { [weak self] in
            guard let self else { return }
            let availability = LanguageAvailability()
            while !Task.isCancelled {
                let status = await availability.status(from: en, to: ru)
                let done = await MainActor.run { () -> Bool in
                    if status == .installed {
                        self.statusLabel.text = "Перевод: 100%"
                        self.pollingTask?.cancel()
                        self.pollingTask = nil
                        UIView.animate(withDuration: 0.3, delay: 2, options: [], animations: {
                            self.statusLabel.alpha = 0
                        }) { _ in
                            self.statusLabel.isHidden = true
                        }
                        return true
                    }
                    self.statusLabel.text = "Перевод: \(min(simulatedPercent, 95))%"
                    self.statusLabel.isHidden = false
                    self.statusLabel.alpha = 1
                    simulatedPercent = min(simulatedPercent + 5, 95)
                    return false
                }
                if done { break }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
}
