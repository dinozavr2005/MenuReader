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
        guard let _ = (scene as? UIWindowScene) else { return }
        injectViewModel()
    }

    /// Инжектирует PriceViewModel и сервис перевода (Apple Translation).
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
        translationHostingController = hosting
        let translationService = AppleTranslationService(holder: holder)
        holder.onSessionReady = { translationService.warmUpInBackground() }
        vc.translationService = translationService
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

