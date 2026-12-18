//
//  GiniCXTransactionSummaryUITests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

// To launch these tests and closely mimic real user behaviour:
// 1. Set "Credentials Set" to "Cross border client" in Settings (for D1–D3).
// 2. Upload to device:
//    "cx_invoice"   — a CX invoice that produces crossBorderPayment extractions (gallery PNG)
//    "sepa_invoice" — a SEPA invoice PDF for the SEPA tests D4 and D5 (Files app)

/**
 Group D — Tests that verify the Transfer Summary screen behaviour for CX and SEPA flows.
 */
class GiniCXTransactionSummaryUITests: GiniBankSDKExampleUITests {

    /*
     To launch these tests and closely mimic real user behaviour
     Please upload to device:
         "cx_invoice"   — CX invoice with crossBorderPayment extractions
         "sepa_invoice" — standard SEPA invoice
     */

    // MARK: - D1

    /**
     Imports a cross-border invoice under the Cross-border product tag and inspects every
     Transfer Summary row.

     Covers the Xray case "specific crossBorderPayment fields shown in Transaction Summary":
     - Settings: Product Tag = Cross-border, File import = PDF & Images.
     - Rows use raw CX extraction names as titles (creditorName, instructedAmount,
       currency, creditorCountry, and creditorIBAN or creditorAccountNumber).
     - Each of those rows shows its extracted value in the text field; all rows are editable.
     - No SEPA-only rows (iban, amountToPay, instantPayment, paymentDueDate, paymentState, …).
     */
    func testCXTransactionSummaryDisplaysExtractions() {
        selectCrossBorderProductTag()
        openSummaryWithGalleryImage()
        /// Fields are keyed by their identifier, which ExtractionResultCell sets from the row
        /// title — so a key proves the row is titled with that raw CX extraction name.
        let fields = transactionSummaryScreen.collectExtractionFields()
        /// Values filled, all rows editable, no SEPA-only rows
        transactionSummaryScreen.assertCrossBorderExtractions(in: fields)
        //Close SDK
        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }

    // MARK: - D2

    /**
     Verifies that the Cross-border product tag routes the document to the CX pipeline and
     that every Transfer Summary row is editable.

     Covers the Xray case "selecting Cross-border flow routes to CX Payments pipeline":
     - Settings: Product Tag = Cross-border.
     - Transfer Summary shows rows titled with raw CX extraction names (creditorName,
       instructedAmount, currency, creditorCountry, creditorIBAN or creditorAccountNumber).
     - All rows are editable: every value field is enabled, and a typed value is kept.
     */
    func testCXTransactionSummaryFieldsAreEditable() {
        selectCrossBorderProductTag()
        openSummaryWithGalleryImage()
        /// Keys are the row titles (see D1); asserts named rows, values and editability
        let fields = transactionSummaryScreen.collectExtractionFields()
        transactionSummaryScreen.assertCrossBorderExtractions(in: fields)
        /// Prove a row accepts input, not only that its field is enabled
        let editedCreditorName = "UI Test Creditor"
        transactionSummaryScreen.replaceValue(named: "creditorName", with: editedCreditorName)
        XCTAssertEqual(transactionSummaryScreen.valueField(named: "creditorName").value as? String,
                       editedCreditorName,
                       "creditorName should keep the typed value.")
        //Close SDK
        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }

    // MARK: - D3

    func testCXTransactionSummaryProceedFlow() {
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
        captureScreen.uploadPhotoButton.tap()
        mainScreen.handlePhotoPermission(answer: true)
        uploadLatestPhotoFromGallery()
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 15))
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton, timeout: 10)
        reviewScreen.processButton.tap()
        //Handle Return Assistant if it appears
        if returnAssistantScreen.getStartedButton.waitForExistence(timeout: 15) {
            returnAssistantScreen.getStartedButton.tap()
            returnAssistantScreen.proceedButton.tap()
        }
        //Tap Only for this transaction if the dialog appears
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 15) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        //Wait for Transfer Summary
        XCTAssertTrue(transactionSummaryScreen.doneButton.waitForExistence(timeout: 15))
        //Tap Done — submits transfer summary and closes the SDK
        transactionSummaryScreen.tapDoneButton()
        //Assert main screen is shown (SDK closed successfully)
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10))
        XCTAssertTrue(mainScreen.photoPaymentButton.isHittable)
    }

    // MARK: - D4

    /**
     SEPA regression: with Product Tag = SEPA the Transfer Summary keeps the standard SEPA
     rows and behaviour.

     Covers the Xray case "SEPA flow regression: standard fields and features unchanged":
     - Settings: Product Tag = SEPA; a standard SEPA invoice is imported.
     - Rows iban, bic, amountToPay, paymentRecipient, paymentPurpose, paymentReference and
       instantPayment are present and editable.
     - No CX rows (creditorAccountNumber, creditorCountry, instructedAmount).
     - IBAN and payment purpose are edited and keep the new values before Done.

     Steps 5 and 6 (Skonto / Return Assistant before the summary) apply only when the
     invoice triggers them; `sepa_invoice` triggers neither. They are covered by
     `GiniSkontoScreenUITests.testSkontoFullFlowWithDiscountViaFiles` and
     `GiniReturnAssistantScreenUITests.testReturnAssistantFullFlow`.
     The expected result "Transfer summary is sent with the new values" is not observable
     from the UI; the test proves the edited values are in the fields when Done is tapped.
     */
    func testSEPATransactionSummaryRegression() {
        /// Select SEPA product tag explicitly
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        settingScreen.selectProductTag(index: 0)
        settingScreen.closeButton.tap()
        /// Import a standard SEPA invoice
        openSummaryWithSEPAInvoice()
        let fields = transactionSummaryScreen.collectExtractionFields()
        transactionSummaryScreen.assertSEPAExtractions(in: fields)
        /// Edit IBAN and payment purpose
        let editedIBAN = "DE89 3704 0044 0532 013000"
        let editedPurpose = "Test"
        transactionSummaryScreen.replaceValue(named: "iban", with: editedIBAN)
        transactionSummaryScreen.replaceValue(named: "paymentPurpose", with: editedPurpose)
        XCTAssertEqual(transactionSummaryScreen.valueField(named: "iban").value as? String,
                       editedIBAN,
                       "iban should keep the edited value.")
        XCTAssertEqual(transactionSummaryScreen.valueField(named: "paymentPurpose").value as? String,
                       editedPurpose,
                       "paymentPurpose should keep the edited value.")
        /// Tap Done — sends the transfer summary and closes the SDK
        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }

    // MARK: - D5

    /**
     Default product tag: without touching the Product Tag setting the SDK runs the SEPA
     extraction flow.

     Covers the Xray case "default productTag behaves as sepaExtractions":
     - Settings: Product Tag shows SEPA selected by default.
     - A standard SEPA invoice reaches the Transfer Summary.
     - SEPA rows (iban, bic, amountToPay, paymentRecipient, paymentPurpose,
       paymentReference, instantPayment) are shown; iban and amountToPay carry values.
     - No CX rows are shown.

     paymentDueDate and paymentState are listed in the case as examples; they appear only
     when the invoice yields them, so they are not required here.
     */
    func testSEPADefaultProductTagShowsSEPAExtractions() {
        /// Confirm SEPA is the default product tag, without changing it
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        XCTAssertTrue(settingScreen.productTagSegmentedControl.buttons.element(boundBy: 0).isSelected,
                      "SEPA should be the default product tag.")
        settingScreen.closeButton.tap()
        /// Import a standard SEPA invoice
        openSummaryWithSEPAInvoice()
        let fields = transactionSummaryScreen.collectExtractionFields()
        transactionSummaryScreen.assertSEPAExtractions(in: fields)
        /// Close SDK
        transactionSummaryScreen.tapDoneButton()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }

    // MARK: - Helpers

    /**
     Selects the Cross-border product tag, confirms File import = PDF & Images, and
     closes Settings.
     */
    private func selectCrossBorderProductTag() {
        mainScreen.configurationButton.tap()
        mainScreen.swipeToElement(element: settingScreen.productTagSegmentedControl, direction: "up")
        settingScreen.selectProductTag(index: 1)
        settingScreen.assertFileImportEnabled()
        settingScreen.closeButton.tap()
    }

    /**
     Starts the photo payment flow, picks the latest gallery image (`cx_invoice.png`),
     processes it, and passes the optional Return Assistant and Transaction Docs screens.
     */
    private func openSummaryWithGalleryImage() {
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
        passOptionalScreensBeforeSummary()
    }

    /**
     Imports `sepa_invoice.pdf` through the Files picker and passes the optional
     Return Assistant and Transaction Docs screens.
     */
    private func openSummaryWithSEPAInvoice() {
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.sepaInvoice)
        passOptionalScreensBeforeSummary()
    }

    /**
     Taps through the Return Assistant and Transaction Docs screens when they appear.
     */
    private func passOptionalScreensBeforeSummary() {
        if returnAssistantScreen.getStartedButton.waitForExistence(timeout: 15) {
            returnAssistantScreen.getStartedButton.tap()
            returnAssistantScreen.proceedButton.tap()
        }
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 15) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
    }
}
