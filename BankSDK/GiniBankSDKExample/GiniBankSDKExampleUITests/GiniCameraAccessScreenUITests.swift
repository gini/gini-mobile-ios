//
//  GiniCameraAccessScreenUITests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest


class GiniCameraAccessScreenUITests: GiniBankSDKExampleUITests {

    /**
     Covers Xray PP-2951 (Photo Payment Scan - Camera permission - Denied): starting a
     scan without camera permission shows the permission dialog; after denying it the
     user cannot continue — the camera access screen is shown and the capture, flash and
     Files buttons are gone — and Cancel leads back to the main screen.

     The capture/flash/Files queries are the same ones other tests wait on positively
     (`GiniErrorScreenUITests`, `GiniCaptureScreenUITests.testFlashButton`), so their
     absence here is a real signal and not an unmatched query. The flash check is only
     meaningful on devices with a flash; the SDK never shows the flash button otherwise.
     */
    func testCameraAccessScreenBackButton() throws {

        /// Reset Camera Access
        app.terminate()
        app.resetAuthorizationStatus(for: .camera)
        app.launch()
        /// Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        /// Assert the camera permission dialog appears and deny it
        mainScreen.answerCameraPermissionDialog(allow: false)
        /// Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        /// Assert the camera access screen is shown instead of the camera
        XCTAssertTrue(cameraAccessScreen.giveAccessButton.firstMatch.waitForExistence(timeout: 10),
                      "Camera access screen is not displayed after denying the camera permission")
        /// Assert the user cannot continue: no capture, flash or Files button
        XCTAssertFalse(captureScreen.captureButton.exists,
                       "Capture button is available although the camera permission was denied")
        XCTAssertFalse(captureScreen.flashOFFButton.exists,
                       "Flash button is available although the camera permission was denied")
        XCTAssertFalse(captureScreen.filesButton.exists,
                       "Files button is available although the camera permission was denied")
        /// Tap Cancel button
        cameraAccessScreen.cancelButtonNavigation.tap()
        /// Assert that Photopayment button is displayed
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5),
                      "Main screen is not displayed after cancelling the camera access screen")
        XCTAssertTrue(mainScreen.photoPaymentButton.isHittable)
        /// Reset Camera Access
        app.resetAuthorizationStatus(for: .camera)
    }
    
    func testCameraAccessScreenHelpButton() throws {
        
        //Reset Camera Access
        app.terminate()
        app.resetAuthorizationStatus(for: .camera)
        app.launch()
        //Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: false)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Help button
        cameraAccessScreen.helpButton.tap()
        //Assert that Help screen is displayed
        XCTAssertTrue(helpScreen.cameraBackButton.isHittable)
        //Reset Camera Access
        app.resetAuthorizationStatus(for: .camera)
    }
    
    /**
     Covers Xray PP-2950 (Photo Payment Scan - Camera permission - Permission dialogue):
     starting a scan with no camera permission granted shows the system dialog asking
     for camera access. The test fails if the dialog does not appear, then denies it and
     checks that "Give access" on the camera access screen opens the Settings app.
     */
    func testCameraAccessScreenGiveAccessButton() throws {

        /// Reset Camera Access
        app.terminate()
        app.resetAuthorizationStatus(for: .camera)
        app.launch()
        /// Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        /// Assert the camera permission dialog appears and deny it
        mainScreen.answerCameraPermissionDialog(allow: false)
        /// Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        /// Tap Give access button
        cameraAccessScreen.giveAccessButton.firstMatch.tap()
        /// Assert that Settings is opened (foreground) — avoid depending on Settings' internal layout,
        /// which varies between iOS versions.
        let settingsApp = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settingsApp.wait(for: .runningForeground, timeout: 5),
                      "Settings.app did not open after tapping Give access")
        /// Reset Camera Access
        app.resetAuthorizationStatus(for: .camera)
    }
}

