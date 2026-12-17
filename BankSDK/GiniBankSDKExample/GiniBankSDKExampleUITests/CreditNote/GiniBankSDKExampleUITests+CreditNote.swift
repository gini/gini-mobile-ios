//
//  GiniBankSDKExampleUITests+CreditNote.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest
import BrowserStackTestHelper

/**
 Timeouts of the shared camera-scan journey.
 */
private enum CameraScanConstants {
    static let injectionTimeout: TimeInterval = 30
    static let captureButtonTimeout: TimeInterval = 10
    static let reviewScreenTimeout: TimeInterval = 15
    static let processEnabledTimeout: TimeInterval = 10
}

/**
 Shared journeys and assertions for the Credit Note Warning flag matrix.

 The manual test cases toggle the backend ("frontend") `creditNoteHintEnabled` client
 configuration flag with Charles. On BrowserStack no proxy is available, so these runs
 launch the app with the `-UITestMockScenario` / `-UITestMockClientConfig` arguments:
 the example app then swaps the network layer for `UITestMockBackend`, which serves the
 `creditNote` scenario payload and a client configuration flag controlled per test class.

 No real backend is involved — any PDF fixture works as the uploaded document, so these
 tests reuse the existing `test_image` fixture.

 | Class                                | Frontend flag | SDK flag | Warning |
 |--------------------------------------|---------------|----------|---------|
 | GiniCreditNoteMockBackendFlagOnUITests  | ON            | ON       | shown   |
 | GiniCreditNoteMockBackendFlagOnUITests  | ON            | OFF      | hidden  |
 | GiniCreditNoteMockBackendFlagOffUITests | OFF           | ON       | hidden  |
 | GiniCreditNoteMockBackendFlagOffUITests | OFF           | OFF      | hidden  |
 */
extension GiniBankSDKExampleUITests {

    /**
     Shared journey for the flag matrix: starts the photo payment flow, uploads a PDF
     fixture through the Files picker, and waits for the (mocked) analysis to finish.
     - Parameters:
       - fileName: Fixture name from `TestFixtures.Files`.
     */
    func uploadDocumentViaFilesAndAwaitAnalysis(fileName: String) {
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: fileName)
        // Open button appears on some iOS versions/flows; safe to skip if absent.
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        waitForAnalysisIfNeeded()
    }

    /**
     Injects an image into the BrowserStack camera feed and waits for the injector to
     report success. A missing or failed injection fails the test here, before the
     capture step.
     - Parameters:
       - imageName: File name of the media listed in the build's `cameraInjectionMedia`.
     */
    func injectIntoCamera(imageName: String) {
        let injector: InjectorProtocol = InjectorFactory.createInstance()
        let injected = expectation(description: "camera injection complete")
        var response: TestHelperResponse?
        injector.injectImage(imageName: imageName) { result in
            response = result
            injected.fulfill()
        }
        wait(for: [injected], timeout: CameraScanConstants.injectionTimeout)
        XCTAssertTrue(response?.isSuccess == true,
                      "Camera injection of '\(imageName)' failed (status \(response?.statusCode ?? -1): \(response?.message ?? "no response")) — check that the build lists the file in cameraInjectionMedia.")
    }

    /**
     Shared camera journey: starts the photo payment flow, scans the injected image with
     the camera, confirms it on the review screen, and waits for the analysis to finish.
     - Parameters:
       - imageName: File name of the media listed in the build's `cameraInjectionMedia`.
     */
    func scanDocumentWithCameraAndAwaitAnalysis(imageName: String) {
        /// Start the photo payment flow
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        /// Scan the document with the camera
        injectIntoCamera(imageName: imageName)
        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: CameraScanConstants.captureButtonTimeout),
                      "Capture button should appear on the camera screen.")
        captureScreen.captureButton.tap()
        /// Confirm the page on the review screen
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: CameraScanConstants.reviewScreenTimeout),
                      "Process button should appear on the review screen.")
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton,
                                                   timeout: CameraScanConstants.processEnabledTimeout)
        reviewScreen.processButton.tap()
        waitForAnalysisIfNeeded()
    }

    /**
     Disables the SDK credit note hint flag through the settings screen.
     */
    func disableCreditNoteSdkFlag() {
        mainScreen.configurationButton.tap()
        settingScreen.setSwitch(nextTo: settingScreen.creditNoteHintCellText, enabled: false)
        settingScreen.closeButton.tap()
        /// Anchor on the main screen so slow dismiss animations (BrowserStack devices)
        /// cannot race the next step.
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5),
                      "Main screen did not reappear after closing the settings screen.")
    }

    /**
     Dismisses the optional transaction docs alert and asserts the Transfer Summary screen.
     - Parameters:
       - alertTimeout: How long to wait for the optional alert before moving on. The wait
         is paid in full whenever the alert is not shown.
     */
    func passTransactionDocsAlertAndAssertSummary(alertTimeout: TimeInterval = 10) {
        /// Transaction docs screen is optional — shown on BrowserStack, may be skipped locally.
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: alertTimeout) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        transactionSummaryScreen.assertExtractionsAreDisplayed()
    }

    /**
     Attaches a screenshot that survives a passing run, for visual review on BrowserStack.
     - Parameters:
       - name: Attachment name shown in the test report.
     */
    func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /**
     Asserts the warning never gated the flow and the document lands on the Transfer
     Summary screen with a filled amount — processed like a regular invoice.
     Anchors on the summary first, then checks the warning is absent, avoiding a fixed
     dead wait for the negative check.
     */
    func assertProcessedLikeRegularInvoice() {
        /// The mock client configuration leaves the transaction docs flag off, so the alert
        /// is normally absent here — keep the wait short.
        passTransactionDocsAlertAndAssertSummary(alertTimeout: 5)
        XCTAssertFalse(creditNoteWarningScreen.title.exists,
                       "Credit Note Warning must not appear for this flag combination.")
        XCTAssertFalse(transactionSummaryScreen.extractionValue(named: "amountToPay").isEmpty,
                       "Expected amountToPay to stay filled when the warning is disabled.")
    }
}
