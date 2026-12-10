//
//  SceneDelegate.swift
//  GiniHealthSDKExample
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import UIKit
import Firebase

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    var coordinator: AppCoordinator!

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        /// UI tests run the host app in a separate process without the XCTest env
        /// var, so detect them via the launch arg the UI test target sets. Skip
        /// Firebase but keep the coordinator running — tests need the real
        /// screens. Kept out of DEBUG so Release-built UI test runs (e.g.
        /// BrowserStack) also skip Firebase.
        let isUITest = CommandLine.arguments.contains("-StartFromCleanState")

        #if DEBUG
        // Unit tests host the test code in-process; skip the whole app lifecycle.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            window = UIWindow(windowScene: windowScene)
            window?.makeKeyAndVisible()
            return
        }
        #endif

        /// Also skip when API_KEY is empty — FirebaseApp.configure() crashes otherwise.
        if !isUITest,
           let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
           let plist = NSDictionary(contentsOfFile: path),
           let apiKey = plist["API_KEY"] as? String,
           !apiKey.isEmpty {
            FirebaseApp.configure()
        }
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        coordinator = AppCoordinator(window: window)
        coordinator.start()

        for context in connectionOptions.urlContexts {
            handle(url: context.url, sourceApplication: context.options.sourceApplication)
        }
    }

    func scene(_ scene: UIScene,
               openURLContexts URLContexts: Set<UIOpenURLContext>) {
        for context in URLContexts {
            handle(url: context.url, sourceApplication: context.options.sourceApplication)
        }
    }

    private func handle(url: URL,
                        sourceApplication: String?) {
        if url.host == "payment-requester" {
            coordinator.processBankUrl(url: url)
        } else {
            coordinator.processExternalDocument(withUrl: url, sourceApplication: sourceApplication)
        }
    }
}
