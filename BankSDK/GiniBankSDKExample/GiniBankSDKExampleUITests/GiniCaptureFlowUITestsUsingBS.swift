//
//  GiniCaptureFlowUITestsUsingBS.swift
//  GiniBankSDKExampleUITests
//
//  Copyright © 2025 Gini GmbH. All rights reserved.
//

import XCTest
import BrowserStackTestHelper

class GiniCaptureFlowUITestsUsingBS: GiniBankSDKExampleUITests {

    // Disables the Return Assistant feature so tests follow a predictable flow on simulator.
    // Without this, the Return Assistant screen may appear unexpectedly after processing, causing tests to fail.
    override var additionalLaunchArguments: [String] { ["-DisableReturnAssistant"] }

    // MARK: - Capture Flow Test for Photopayment flow using Browserstack

    func testPPCaptureFlow() throws {
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()

        let injector: InjectorProtocol = InjectorFactory.createInstance()
        let injected = expectation(description: "camera injection complete")
        injector.injectImage(imageName: "Photopayment_Invoice1.png") { _ in
            injected.fulfill()
        }
        wait(for: [injected], timeout: 30)

        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 10), "Capture button should appear")
        captureScreen.captureButton.tap()

        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 15), "Process button should appear in review screen")
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton, timeout: 10)
        reviewScreen.processButton.tap()

        XCTAssertTrue(transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5), "Transaction docs option should appear")
        transactionDocsScreen.onlyForThisTransaction.tap()

        let doneButton = app.navigationBars.buttons["Done"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 10), "Done button should exist on the extraction screen")

        let ibanContainer = app.otherElements.containing(.staticText, identifier: "iban").firstMatch
        XCTAssertTrue(ibanContainer.waitForExistence(timeout: 5), "IBAN field container should exist on the extraction screen")
        let ibanField = ibanContainer.textFields.firstMatch
        XCTAssertTrue(ibanField.exists, "IBAN text field should exist")
        XCTAssertFalse((ibanField.value as? String)?.isEmpty ?? true, "IBAN field should not be empty")

        doneButton.tap()

        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5), "Should return to main screen after tapping Done")
    }
    
    // MARK: - Capture Flow Test for CX payment using Browserstack - need to check the image used here its not completely injecting into the BS camera looks like some dimention issue
    
    func testCXCaptureFlow() throws {
        mainScreen.configurationButton.tap()
        let crossBorderButton = app.buttons["Cross-border"]
        XCTAssertTrue(crossBorderButton.waitForExistence(timeout: 5), "Cross-border option should exist in Product Tag section")
        crossBorderButton.tap()

        settingScreen.closeButton.tap()
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()

        let injector: InjectorProtocol = InjectorFactory.createInstance()
        let injected = expectation(description: "camera injection complete")
        injector.injectImage(imageName: "Swift_AccNo_routing_DOLL.png") { _ in
            injected.fulfill()
        }
        wait(for: [injected], timeout: 30)

        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 10), "Capture button should appear")
        captureScreen.captureButton.tap()

        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 15), "Process button should appear in review screen")
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton, timeout: 10)
        reviewScreen.processButton.tap()

        XCTAssertTrue(transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5), "Transaction docs option should appear")
        transactionDocsScreen.onlyForThisTransaction.tap()

        let doneButton = app.navigationBars.buttons["Done"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 10), "Done button should exist on extraction screen")

        verifyCXExtractionFields()

        doneButton.tap()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5), "Should return to main screen after tapping Done")
    }

    // MARK: - File upload Flow Test for CX payment using Browserstack

    /**
     Imports a single-page cross-border PDF through the Files picker under the
     Cross-border product tag and verifies the CX pipeline processed it.

     Covers the Xray case "PDF imported via Documents is processed in the CX pipeline":
     - Settings: Product Tag = Cross-border, File import = PDF or PDF & Images.
     - The PDF is accepted — no format-rejection error screen.
     - The Transfer Summary shows CX extraction rows with values.

     Step "PDF loads in review screen" does not apply on iOS: imported PDFs go straight
     to analysis without a review screen.
     */
    func testCXCaptureFlowFileUpload() throws {
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        settingScreen.selectProductTag(index: 1)
        settingScreen.assertFileImportEnabled(allowedIndices: [SettingScreen.fileImportPDFIndex,
                                                               SettingScreen.fileImportPDFAndImagesIndex])
        settingScreen.closeButton.tap()

        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.cxInvoice)

        //Transaction docs screen is optional — shown on BrowserStack, may be skipped locally.
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }

        /// Anchor on the Transfer Summary first, then check the error screen is absent.
        XCTAssertTrue(transactionSummaryScreen.doneButton.waitForExistence(timeout: 30),
                      "Transfer Summary should appear for a cross-border PDF.")
        XCTAssertFalse(errorScreen.errorTitle.exists, "The PDF must not be rejected with an error.")
        let fields = transactionSummaryScreen.collectExtractionFields()
        transactionSummaryScreen.assertCrossBorderExtractions(in: fields)

        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5), "Should return to main screen")
    }

    // MARK: - Upload photo from gallery Flow Test for CX payment using Browserstack

    func testCXflowGalleryUpload() {
        mainScreen.configurationButton.tap()
        let crossBorderButton = app.buttons["Cross-border"]
        XCTAssertTrue(crossBorderButton.waitForExistence(timeout: 5), "Cross-border option should exist in Product Tag section")
        crossBorderButton.tap()

        settingScreen.closeButton.tap()
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadPhotoButton.tap()
        mainScreen.handlePhotoPermission(answer: true)
        uploadLatestPhotoFromGallery()

        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 15))
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton, timeout: 10)
        reviewScreen.processButton.tap()

        //Transaction docs screen is optional — shown on BrowserStack, may be skipped locally.
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }

        let doneButton = app.navigationBars.buttons["Done"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 10), "Done button should exist on extraction screen")

        verifyCXExtractionFields()

        doneButton.tap()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5), "Should return to main screen after tapping Done")
    }

    // MARK: - Helpers

    /**
     Asserts that the CX extraction screen shows cross-border fields and that at least one
     key payment field carries an extracted value. Reads the value text fields by
     identifier — never the row title labels.
     */
    private func verifyCXExtractionFields() {
        let report = cxExtractionScreen.verifyExtractionFields()
        XCTAssertFalse(report.found.isEmpty,
                       "None of the expected CX extraction fields were found on the extraction screen")
        XCTAssertTrue(cxExtractionScreen.verifyKeyFieldsHaveValues(),
                      "All key payment fields (\(CXExtractionScreen.keyFieldIdentifiers)) are empty or not found")
    }
}
