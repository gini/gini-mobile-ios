//
//  GiniCXNoResultsUITests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

// To launch these tests and closely mimic real user behaviour:
// 1. Set "Credentials Set" to "Cross border client" in Settings.
// 2. Upload to device: "no_results_invoice" — a document that produces no CX extractions
//    (e.g. a blank page or an image irrelevant to cross-border payments), and
//    "cx_invoice" — a valid CX invoice PDF for the retry flow E2.

/**
 Group E — Tests that verify the No-Results screen is shown when CX analysis returns
 no `compoundExtractions.crossBorderPayment` data.
 */
class GiniCXNoResultsUITests: GiniBankSDKExampleUITests {

    /*
     To launch these tests and closely mimic real user behaviour
     Please upload to device:
         "no_results_invoice" — a document the CX backend cannot extract payments from
     */

    // MARK: - E1

    /**
     Uploads a document without cross-border payment data and leaves the No-Results
     screen through "Enter manually".

     Covers the Xray case "tapping Enter manually from the No-Results screen":
     - Analysis completes without an error screen.
     - The No-Results screen is shown instead of the Transfer Summary. The Error screen
       shares the "Enter manually" button, so the test also asserts the Error title is absent.
     - "Enter manually" hands control back to the demo app (its results-delegate alert),
       and confirming it returns to the home screen.
     */
    func testCXNoResultsScreenIsDisplayedWhenNoExtractions() {
        //Select Cross-border product tag
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        settingScreen.selectProductTag(index: 1)
        //Close settings
        settingScreen.closeButton.tap()
        //Launch scanning flow
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: TestFixtures.Files.noResultsInvoice)
        //Open button appears on some iOS versions/flows; safe to skip if absent.
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        //Transaction docs screen is optional — shown on BrowserStack, may be skipped locally.
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        //Assert the No-Results screen (retry button) appears instead of Transfer Summary
        XCTAssertTrue(noResultsScreen.waitForExistence(timeout: 30),
                      "No-Results screen should be displayed when CX backend returns no extractions.")
        //Assert Transfer Summary Done button is NOT shown
        XCTAssertFalse(transactionSummaryScreen.doneButton.exists,
                       "Transfer Summary should not appear when there are no CX extractions.")
        /// "Enter manually" is shared with the Error screen — prove this is not the Error screen
        XCTAssertFalse(errorScreen.errorTitle.exists,
                       "Analysis should complete without an error; expected No-Results, not the Error screen.")
        /// Tap Enter manually
        noResultsScreen.enterManuallyButton.tap()
        /// The demo app confirms the giniCaptureDidEnterManually callback with an alert
        let enterManuallyAlert = app.alerts.firstMatch
        XCTAssertTrue(enterManuallyAlert.waitForExistence(timeout: 5),
                      "The demo app should receive the enter-manually callback.")
        enterManuallyAlert.buttons.firstMatch.tap()
        /// Assert the home screen is shown
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5),
                      "Enter manually should return the user to the home screen.")
        XCTAssertTrue(mainScreen.photoPaymentButton.isHittable)
    }

    // MARK: - E2

    /**
     Goes back to the camera from the No-Results screen and completes a full CX flow with
     a valid cross-border document in the same session.

     Covers the Xray case "full scan-to-summary flow after returning from No-Results":
     - A document without CX payment data is analysed without an error screen.
     - The No-Results screen is shown instead of the Transfer Summary.
     - Back on the camera, a valid CX invoice is analysed without error.
     - The Transfer Summary shows the extracted CX fields and a Done button.
     */
    func testCXNoResultsScreenRetryAction() {
        // Select Cross-border product tag
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        settingScreen.selectProductTag(index: 1)
        // Close settings
        settingScreen.closeButton.tap()
        // Launch scanning flow
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: TestFixtures.Files.noResultsInvoice)
        // Open button appears on some iOS versions/flows; safe to skip if absent.
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        // Transaction docs screen is optional — shown on BrowserStack, may be skipped locally.
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        // Wait for No-Results screen
        XCTAssertTrue(noResultsScreen.waitForExistence(timeout: 30))
        XCTAssertFalse(transactionSummaryScreen.doneButton.exists,
                       "Transfer Summary should not appear when there are no CX extractions.")
        XCTAssertFalse(errorScreen.errorTitle.exists,
                       "Analysis should complete without an error; expected No-Results, not the Error screen.")
        //Navigate back to the camera (retake button when present, nav back otherwise)
        noResultsScreen.goBackToCamera()
        //Assert camera capture screen is shown again
        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 5))
        XCTAssertTrue(captureScreen.captureButton.isHittable)
        /// Upload a valid CX invoice in the same session
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: TestFixtures.Files.cxInvoice)
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        waitForAnalysisIfNeeded()
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        /// Assert the Transfer Summary with CX fields and a Done button
        XCTAssertTrue(transactionSummaryScreen.doneButton.waitForExistence(timeout: 30),
                      "Transfer Summary should appear after retrying with a valid CX invoice.")
        XCTAssertFalse(errorScreen.errorTitle.exists, "The retry analysis should complete without an error.")
        let fields = transactionSummaryScreen.collectExtractionFields()
        transactionSummaryScreen.assertCrossBorderExtractions(in: fields)
        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }
}
