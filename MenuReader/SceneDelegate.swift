//
//  SceneDelegate.swift
//  MenuReader
//
//  Created by Buikliskii Vladimir on 14.02.2026.
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    /// Держит hosting controller моста SwiftUI для Apple Translation.
    private var translationHostingController: UIViewController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard (scene as? UIWindowScene) != nil else { return }
        // Инжектим после того, как система установит window и rootViewController (из storyboard)
        DispatchQueue.main.async { [weak self] in
            self?.injectViewModel()
        }
    }

    /// Инжектирует ViewModel, камеру, распознаватель текста и сервис перевода (Apple Translation).
    private func injectViewModel() {
        guard let root = window?.rootViewController else { return }
        let vc: ViewController?
        if let r = root as? ViewController {
            vc = r
        } else if let nav = root as? UINavigationController,
                  let r = nav.viewControllers.first as? ViewController {
            vc = r
        } else {
            vc = nil
        }
        guard let vc = vc else { return }

        vc.viewModel = PriceViewModel.shared
        vc.cameraManager = CameraManager()
        vc.textRecognizer = MenuTextRecognizer()

        let (translationService, hosting) = TranslationComposition.injectTranslation(into: vc)
        vc.translationService = translationService
        translationHostingController = hosting

        vc.configureCameraIfNeeded()
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
        // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
    }


}

