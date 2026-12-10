//
//  GiniBankSDKExampleSwiftUIApp.swift
//
//  Copyright © 2025 Gini GmbH. All rights reserved.
//

import SwiftUI
import GiniCaptureSDK
import Firebase

@main
struct GiniBankSDKExampleSwiftUIApp: App {

    init() {
        configureFirebase()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(delegate: AppDelegate.shared, clientId: clientID)
        }
    }

    private func configureFirebase() {
        /// Skip when API_KEY is empty — FirebaseApp.configure() crashes otherwise.
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let plist = NSDictionary(contentsOfFile: path),
              let apiKey = plist["API_KEY"] as? String,
              !apiKey.isEmpty else {
            return
        }
        FirebaseApp.configure()
    }
}

class AppDelegate: ContentViewDelegate {
    
    static let shared = AppDelegate()
    
    func didSelectEntryPoint(_ entryPoint: GiniCaptureSDK.GiniConfiguration.GiniEntryPoint) {
        // Handle entry point selection
        print("Selected entry point: \(entryPoint)")
    }
    
    func didSelectSettings() {
        // Handle settings tap
        print("Settings tapped")
    }
    
    func didTapTransactionList() {
        // Handle transaction list tap
        print("Transaction list tapped")
    }
}
