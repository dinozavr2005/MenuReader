//
//  TranslationComposition.swift
//  MenuReader
//
//  Фабрика: создаёт и внедряет сервис перевода и SwiftUI-мост для Apple Translation.
//

import UIKit
import SwiftUI

enum TranslationComposition {

    /// Создаёт holder, SwiftUI-мост, hosting controller и сервис перевода; добавляет hosting как дочерний VC. Возвращает сервис и hosting для хранения ссылки.
    static func injectTranslation(into vc: UIViewController) -> (translationService: TranslationServiceProtocol, hostingController: UIViewController) {
        let holder = AppleTranslationSessionHolder()
        let bridgeView = TranslationSessionBridgeView(holder: holder)
        let hosting = UIHostingController(rootView: bridgeView)
        hosting.view.backgroundColor = .clear
        hosting.view.alpha = 0.01
        hosting.view.isUserInteractionEnabled = false
        hosting.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
        vc.addChild(hosting)
        vc.view.insertSubview(hosting.view, at: 0)
        hosting.didMove(toParent: vc)

        let translationService = AppleTranslationService(holder: holder)
        holder.onSessionReady = { translationService.warmUpInBackground() }

        return (translationService, hosting)
    }
}
