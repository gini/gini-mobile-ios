//
//  GiniBankSDKExampleUITests+FraudMock.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Shared helpers for mock-backend fraud UI tests. Sets `launchArguments`
 directly (not via `additionalLaunchArguments` + `relaunch()`) because
 `NSUserDefaults` parses duplicate `-key value` entries first-wins. Bundles a
 2 s analysis delay so `fetchConfigurations` wins the race against `analyse`.
 */
extension GiniBankSDKExampleUITests {

    /**
     Terminates the app and relaunches it with one authoritative
     `-UITestMockScenario` / `-UITestMockClientConfig` pair.
     - Parameters:
       - scenario: The `UITestMockScenario` raw value to activate.
       - clientConfig: Comma-separated `flag=bool` overrides for the client
         configuration. Defaults to just `fraudSignalsEnabled=true`.
     */
    func launchFraudMock(scenario: String,
                         clientConfig: String = "fraudSignalsEnabled=true") {
        app.terminate()
        app.launchArguments = ["-StartFromCleanState", "YES",
                               "-UITestMockScenario", scenario,
                               "-UITestMockClientConfig", clientConfig,
                               "-UITestMockAnalysisDelaySeconds", "6"]
        app.launch()
    }

    /**
     Opens the photo-payment flow, imports the shared stand-in PDF through
     the Files picker, and waits for the mock backend to drive the analysis
     to completion.
     */
    func runFraudMockFlow() {
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: TestFixtures.Files.testImage)
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        waitForAnalysisIfNeeded()
    }
}
