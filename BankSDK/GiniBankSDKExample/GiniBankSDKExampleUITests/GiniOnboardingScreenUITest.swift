//
//  GiniOnboardingScreenUITest.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest
import GiniBankSDK


class GiniOnboardingScreenUITest: GiniBankSDKExampleUITests {
    
    /**
     Xray PP-3410 (Fresh Install: Onboarding: View every onboarding screen) and PP-2664
     (Onboarding screen, steps 1–7).

     Goes through all four onboarding pages with Next. On every page it checks the title, the body
     text and the illustration, Next at the bottom and Skip in the top right corner. On the last
     page it checks that Skip is gone and the button reads "Get Started", then taps it and checks
     that the camera opens.

     "Fresh install" is reproduced with `-StartFromCleanState`, which wipes the app's
     UserDefaults and Documents on launch: a real reinstall is not possible inside an XCUITest
     run on BrowserStack.
     */
    func testOnboardingGetStartedButton() throws {
        openOnboarding()
        let pages = [onboadingScreen.flatPaperPage,
                     onboadingScreen.goodLightingPage,
                     onboadingScreen.multiPagesPage]
        let nextPages = [onboadingScreen.goodLightingPage,
                         onboadingScreen.multiPagesPage,
                         onboadingScreen.qrCodePage]
        for (page, nextPage) in zip(pages, nextPages) {
            /// Assert the page content and its Next and Skip buttons
            onboadingScreen.verifyPageContent(page)
            onboadingScreen.verifyNavigationControls(isLastPage: false)
            /// Tap Next button
            onboadingScreen.tapNextAndWaitFor(nextPage.title)
        }
        /// Assert the last page: its content, Get Started, no Skip
        onboadingScreen.verifyPageContent(onboadingScreen.qrCodePage)
        onboadingScreen.verifyNavigationControls(isLastPage: true)
        /// Tap Get Started button
        onboadingScreen.getStartedButton.tap()
        /// Assert Take picture button is displayed
        assertCameraShown()
    }

    /**
     Xray PP-3413 (Fresh Install: Onboarding: Skip after the "Good lighting" second screen).

     Moves to the second page with Next, checks that the "Good lighting" page is on screen with
     its body text and illustration, taps Skip and checks that the camera opens.
     */
    func testOnboardingSkipOnSecondPageOpensCamera() throws {
        openOnboarding()
        /// Tap Next button and wait for the second page
        onboadingScreen.tapNextAndWaitFor(onboadingScreen.goodLightingTitle)
        /// Assert the second page is displayed
        onboadingScreen.verifyPageContent(onboadingScreen.goodLightingPage)
        /// Tap Skip button
        onboadingScreen.tapSkip()
        /// Assert Take picture button is displayed
        assertCameraShown()
    }

    func testOnboardingSwipeAction() throws {

    //Preconditions
        //Open settings screen
        mainScreen.configurationButton.tap()
        //Enable Onboarding at every launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingEveryLaunchSwitch, enabled: true)
        //Disable Onboarding at first launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingAtFirstLaunchSwitch, enabled: false)
        settingScreen.closeButton.tap()
    //Test Case
        //Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Tap Next button
        onboadingScreen.nextButton.tap()
        //Tap Next button
        onboadingScreen.nextButton.tap()
        //Swipe Left
        app.swipeLeft()
        //Tap Get Started butto
        onboadingScreen.getStartedButton.tap()
        //Assert Take pickrute button is displayed
        XCTAssertTrue(captureScreen.captureButton.isHittable)
    }

    /// The top-navigation Skip control must be the only skip path;
    /// no `skipBottomBar*` / `bottomNavigation*` element may render.
    func testOnboardingSkipButtonIsTopNavOnly() throws {
    //Preconditions
        //Open settings screen
        mainScreen.configurationButton.tap()
        //Enable Onboarding at every launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingEveryLaunchSwitch, enabled: true)
        //Disable Onboarding at first launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingAtFirstLaunchSwitch, enabled: false)
        settingScreen.closeButton.tap()

    //Test Case
        //Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Tap Next button
        onboadingScreen.nextButton.tap()

        //Assert the top-nav Skip button is hittable
        XCTAssertTrue(onboadingScreen.skipButton.isHittable,
                      "Top-nav Skip button must be the sole skip control")

        //Assert no bottom-nav / skipBottomBar element rendered
        let bottomNavPredicate = NSPredicate(format:
            "identifier CONTAINS[c] 'bottomNav' OR identifier CONTAINS[c] 'skipBottomBar'")
        XCTAssertEqual(app.buttons.matching(bottomNavPredicate).count,
                       0,
                       "No element whose identifier contains 'bottomNav' or 'skipBottomBar' may exist — the bottom-nav surface is not supported")
    }

    func testOnboardingSwipePages() throws {
        //Preconditions
        //Open settings screen
        mainScreen.configurationButton.tap()
        //Enable Onboarding at every launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingEveryLaunchSwitch, enabled: true)
        //Disable Onboarding at first launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingAtFirstLaunchSwitch, enabled: false)
        settingScreen.closeButton.tap()
        //Test Case
        //Tap Photopaymen button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Tap Next button
        onboadingScreen.nextButton.tap()
        //Tap Next button
        onboadingScreen.nextButton.tap()
        //Swipe Left
        app.swipeLeft()
        //Tap Get Started button
        onboadingScreen.getStartedButton.tap()
        //Assert Take picture button is displayed
        XCTAssertTrue(captureScreen.captureButton.isHittable)
    }

    /**
     Xray PP-2980 (Page 1 – Flat paper with text), PP-2981 (Page 2 – Good lighting with text),
     PP-2982 (Page 3 – Add multiple pages with text), PP-2983 (Page 4 – QR code supported with
     text) and PP-2664 (Onboarding screen, steps 1–7).

     Swipes forward through the four onboarding pages and back to the first page. On every page
     it checks the title, the body text and the illustration, and the navigation controls: Next
     at the bottom and Skip in the top right corner, on the last page Get Started and no Skip.
     */
    func testOnboardingSwipeForwardAndBackThroughAllPages() throws {
        openOnboarding()
        /// Assert the first page
        onboadingScreen.verifyPageContent(onboadingScreen.flatPaperPage)
        onboadingScreen.verifyNavigationControls(isLastPage: false)
        /// Swipe forward to the last page
        onboadingScreen.swipeToNextPage()
        onboadingScreen.verifyPageContent(onboadingScreen.goodLightingPage)
        onboadingScreen.verifyNavigationControls(isLastPage: false)
        onboadingScreen.swipeToNextPage()
        onboadingScreen.verifyPageContent(onboadingScreen.multiPagesPage)
        onboadingScreen.verifyNavigationControls(isLastPage: false)
        onboadingScreen.swipeToNextPage()
        onboadingScreen.verifyPageContent(onboadingScreen.qrCodePage)
        /// Assert the last page shows Get Started and no Skip button
        onboadingScreen.verifyNavigationControls(isLastPage: true)
        /// Swipe back to the first page
        onboadingScreen.swipeToPreviousPage()
        onboadingScreen.waitForPage(onboadingScreen.multiPagesTitle)
        /// Assert Skip is back and Get Started is gone
        onboadingScreen.verifyNavigationControls(isLastPage: false)
        onboadingScreen.swipeToPreviousPage()
        onboadingScreen.waitForPage(onboadingScreen.goodLightingTitle)
        onboadingScreen.swipeToPreviousPage()
        onboadingScreen.waitForPage(onboadingScreen.flatPaperTitle)
    }

    /**
     Taps Skip on the first page ("Flat paper within the frame") and checks that the camera opens.
     */
    func testOnboardingSkipOnFirstPageOpensCamera() throws {
        openOnboarding()
        /// Tap Skip button
        onboadingScreen.tapSkip()
        /// Assert Take picture button is displayed
        assertCameraShown()
    }

    /**
     Taps Skip on the third page ("Add multiple pages") and checks that the camera opens.
     */
    func testOnboardingSkipOnThirdPageOpensCamera() throws {
        openOnboarding()
        /// Go to the third page
        onboadingScreen.tapNextAndWaitFor(onboadingScreen.goodLightingTitle)
        onboadingScreen.tapNextAndWaitFor(onboadingScreen.multiPagesTitle)
        /// Tap Skip button
        onboadingScreen.tapSkip()
        /// Assert Take picture button is displayed
        assertCameraShown()
    }

    /**
     Xray PP-2987 (Onboarding – Configuration – First launch switch on) and PP-2664
     (Onboarding screen, step 8).

     Turns "Onboarding screens at first launch" on and "at every launch" off, with the default
     SEPA product tag, and opens the scanning flow from the camera icon of the IBAN field: the
     onboarding is shown. After Skip, the app is killed and relaunched keeping its saved state,
     and the flow is opened again from the Photopayment button: the camera opens and the
     onboarding is not shown again.

     The settings screen does not save its switches, so after the relaunch the app is back on
     the SDK defaults: first launch on, every launch off — the same switch state as before the
     kill. The test deliberately does not set the switches again after the relaunch:
     `tapSwitchNextToTextElement` taps once and then corrects, which briefly turns "first launch"
     off, and that resets the SDK's "onboarding shown" flag (`SettingsViewModel`), so the
     onboarding would show again.
     */
    func testOnboardingFirstLaunchOnlyShowsOnceAcrossRelaunch() throws {
        /// Open settings screen
        mainScreen.configurationButton.tap()
        /// Enable Onboarding at first launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingAtFirstLaunchSwitch, enabled: true)
        /// Disable Onboarding at every launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingEveryLaunchSwitch, enabled: false)
        settingScreen.closeButton.tap()
        /// Open the scanning flow from the IBAN field
        XCTAssertTrue(mainScreen.cameraIconButton.waitForExistence(timeout: OnboardingScreen.Constants.pageTimeout),
                      "Camera icon of the IBAN field not found")
        mainScreen.cameraIconButton.tap()
        /// Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        /// Assert the onboarding is shown on the first launch
        onboadingScreen.waitForPage(onboadingScreen.flatPaperTitle,
                                    timeout: OnboardingScreen.Constants.firstPageTimeout)
        /// Skip it and assert the camera opens
        onboadingScreen.tapSkip()
        assertCameraShown()

        /// Kill the app and relaunch it for the same user
        relaunchKeepingState()

        /// Open the scanning flow again
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: OnboardingScreen.Constants.firstPageTimeout),
                      "Main screen not shown after the relaunch")
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        /// Assert the camera opens
        assertCameraShown()
        /// Assert the onboarding does not appear over the camera within its presentation delay
        XCTAssertFalse(onboadingScreen.flatPaperTitle.element.waitForExistence(timeout: OnboardingScreen.Constants.absenceTimeout),
                       "Onboarding must not be shown again after a relaunch when only the first-launch switch is on")
        XCTAssertFalse(onboadingScreen.skipButton.exists,
                       "Onboarding Skip button must not be shown after the relaunch")
        /// Assert the camera is still the screen on top
        XCTAssertTrue(captureScreen.captureButton.isHittable,
                      "Camera must still be on screen after the onboarding presentation delay")
    }

    /**
     Waits until the camera screen is on screen and its capture button can be tapped.

     A plain `waitForExistence` is not enough: the SDK presents the onboarding over the camera,
     so the capture button exists underneath it while the onboarding is still shown.
     */
    private func assertCameraShown(file: StaticString = #filePath,
                                   line: UInt = #line) {
        onboadingScreen.waitUntilShown(captureScreen.captureButton,
                                       name: "Take picture button",
                                       timeout: OnboardingScreen.Constants.cameraTimeout,
                                       file: file,
                                       line: line)
    }

    /**
     Kills the app and launches it again without `-StartFromCleanState`.

     The base class's `relaunch()` always passes `-StartFromCleanState`, which wipes the app's
     UserDefaults — including the SDK's record that the onboarding was already shown — so it
     cannot simulate the same user opening the app again.
     */
    private func relaunchKeepingState() {
        app.terminate()
        app.launchArguments = additionalLaunchArguments
        app.launch()
    }

    /**
     Shows the onboarding on its first page, with the same preconditions as the tests above:
     onboarding at every launch on, at first launch off, camera access allowed.
     */
    private func openOnboarding() {
        /// Open settings screen
        mainScreen.configurationButton.tap()
        /// Enable Onboarding at every launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingEveryLaunchSwitch, enabled: true)
        /// Disable Onboarding at first launch switch
        mainScreen.tapSwitchNextToTextElement(text: settingScreen.onboardingAtFirstLaunchSwitch, enabled: false)
        settingScreen.closeButton.tap()
        /// Tap Photo payment button
        mainScreen.photoPaymentButton.tap()
        /// Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        /// Assert the first page is shown
        onboadingScreen.waitForPage(onboadingScreen.flatPaperTitle,
                                    timeout: OnboardingScreen.Constants.firstPageTimeout)
    }
}
