//
//  GiniCaptureScreenUITests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest

class GiniCaptureScreenUITests: GiniBankSDKExampleUITests {
    
    func testCancelButtonInMenu() throws {

        //No Cancel button on iPad
        if UIDevice.current.userInterfaceIdiom == .pad {
               throw XCTSkip("Skipping test on iPad")
           }
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()

        //Wait for the sheet to appear (Upload files is one of its actions)
        XCTAssertTrue(captureScreen.uploadFilesButton.waitForExistence(timeout: 5),
                      "Files menu did not appear")

        if #available(iOS 26.0, *) {
            //iOS 26: the sheet's Cancel action is drawn visually at the bottom of the sheet
            //but is not exposed to accessibility. Tap its screen position directly.
            captureScreen.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.96)).tap()
        } else {
            //iOS < 26: tap the sheet's Cancel button as before.
            captureScreen.cancelButtonInMenu.tap()
        }

        //Assert the sheet was dismissed by verifying a sheet-only action is no longer hittable
        XCTAssertFalse(captureScreen.uploadFilesButton.isHittable)
    }
    
    func testUploadFilesButtonInMenu() {
        
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload files button
        captureScreen.uploadFilesButton.tap()
        //Assert Cancel button isn't displayed
        XCTAssertFalse(captureScreen.cancelButtonInMenu.isHittable)
    }
    
    func testUploadPhotosButtonInMenu() {
        
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload photo button
        captureScreen.uploadPhotoButton.tap()
        //Handle photo permission so it doesn't pollute subsequent tests
        mainScreen.handlePhotoPermission(answer: true)
        //Assert Capture button isn't displayed
        //XCTAssertFalse(captureScreen.captureButton.isHittable)
    }
    
    /**
     Covers Xray PP-2942 (Flash On/Off - Config - Flash default setting on): with the
     "Display flash button" setting (`flashToggleEnabled`) turned on, the flash button is
     visible on the camera screen and toggles between Off and On.

     The setting is turned on explicitly instead of relying on the example app's default.
     The settings row is only shown on devices that have a flash.
     */
    func testFlashButton() {

        /// Turn on the "Display flash button" setting
        mainScreen.configurationButton.tap()
        settingScreen.setSwitch(settingScreen.flashToggleSwitch, enabled: true)
        settingScreen.closeButton.tap()
        /// Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        /// Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        /// Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        /// Assert the flash button is visible on the camera screen (default state Off)
        XCTAssertTrue(captureScreen.flashOFFButton.waitForExistence(timeout: 10),
                      "Flash button is not displayed on the camera screen")
        XCTAssertTrue(captureScreen.flashOFFButton.isHittable,
                      "Flash button is displayed but not hittable")
        /// Tap Flash Off button
        captureScreen.flashOFFButton.tap()
        /// Assert the flash switched to On
        XCTAssertTrue(captureScreen.flashOFFButton.waitForNonExistence(timeout: 5),
                      "Flash button still shows Off after tapping it")
        XCTAssertTrue(captureScreen.flashONButton.waitForExistence(timeout: 5),
                      "Flash button does not show On after tapping it")
        /// Tap Flash On button
        captureScreen.flashONButton.tap()
        /// Assert the flash switched back to Off
        XCTAssertTrue(captureScreen.flashONButton.waitForNonExistence(timeout: 5),
                      "Flash button still shows On after tapping it")
        XCTAssertTrue(captureScreen.flashOFFButton.waitForExistence(timeout: 5),
                      "Flash button does not show Off after tapping it")
    }
    
    func testCancelNavigationButton() {
        
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Cancel button
        captureScreen.cancelButtonNavigation.tap()
        //Assert Photopayment button is displayed
        XCTAssertTrue(mainScreen.photoPaymentButton.isHittable)
    }
}

