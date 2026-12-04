//
//  GiniCreditNoteScanFlagOffUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Camera-scan variants of the "flag off" cases: with the SDK credit note hint flag OFF, a
 document scanned with the camera is processed like any other invoice and never shows the
 Credit Note Warning.

 - `testScannedSkontoInvoiceProcessedNormallyWhenSdkFlagOff` scans a regular Skonto invoice:
   Skonto screen, then the Transfer Summary. A regular invoice never triggers the warning,
   so this case covers the camera path, not the flag.
 - `testScannedCreditNoteProcessedNormallyWhenSdkFlagOff` scans a credit note. With the flag
   ON the same document shows the warning, so this is the case that fails when the flag is
   ignored on the camera path.

 Real backend, default launch arguments. The camera frame is injected by BrowserStack, so
 the build must enable camera image injection and carry `skonto_past_camera.png` and
 `credit_note.png` in `cameraInjectionMedia` (see `Scripts/bs_run_credit_note.sh`).

 Preconditions:
 - The Gini backend recognises the Skonto discount on `skonto_past_camera.png`.
 - The Gini backend classifies the scanned `credit_note.png` as a credit note and the
   backend flag `creditNoteHintEnabled` is on — otherwise the credit note case passes
   without exercising the SDK flag. `GiniCreditNoteScanFlagOnUITests` is the control:
   it scans the same image with the flag ON and expects the warning.
 - The SDK credit note hint flag is ON by default
   (`GiniCreditNoteScreenUITests.testCreditNoteFlagIsEnabledByDefault`); the tests turn it OFF.
 */
class GiniCreditNoteScanFlagOffUITests: GiniBankSDKExampleUITests {

    private enum Constants {
        static let skontoScreenTimeout: TimeInterval = 15
        static let proceedButtonTimeout: TimeInterval = 10
        /**
         Extraction row the SDK strips from a credit note only when the warning is active.
         */
        static let amountExtraction = "amountToPay"
        /**
         Extraction rows that must carry a value for a regular invoice.
         */
        static let requiredExtractions = ["amountToPay", "iban", "paymentRecipient"]
        /**
         The reference is delivered under either name, depending on the document.
         */
        static let referenceExtractions = ["paymentPurpose", "paymentReference"]
    }

    func testScannedSkontoInvoiceProcessedNormallyWhenSdkFlagOff() throws {
        /// Turn the SDK credit note hint flag OFF (it is ON by default)
        disableCreditNoteSdkFlag()
        scanDocumentWithCameraAndAwaitAnalysis(imageName: TestFixtures.Camera.skontoPast)
        /// Assert the invoice-specific screen (Skonto) is displayed
        XCTAssertTrue(skontoScreen.gotItButton.waitForExistence(timeout: Constants.skontoScreenTimeout),
                      "Expected the Skonto screen for the scanned invoice — check that the backend recognises the Skonto discount on the injected image.")
        attachScreenshot(named: "credit-note-scan-flag-off-skonto")
        skontoScreen.gotItButton.tap()
        XCTAssertTrue(skontoScreen.proceedButton.waitForExistence(timeout: Constants.proceedButtonTimeout),
                      "Proceed button should appear on the Skonto screen.")
        skontoScreen.proceedButton.tap()
        /// Anchor on the Transfer Summary first, then assert the warning never appeared
        passTransactionDocsAlertAndAssertSummary()
        XCTAssertFalse(creditNoteWarningScreen.title.exists,
                       "Credit Note Warning must not appear for a regular invoice with the SDK flag OFF.")
        /// Read every row in on-screen order (the summary sorts rows by name) before
        /// asserting: the page object only scrolls down, so a row that was scrolled past
        /// cannot be read afterwards.
        let rowNames = (Constants.requiredExtractions + Constants.referenceExtractions).sorted()
        var values: [String: String] = [:]
        for name in rowNames {
            values[name] = transactionSummaryScreen.extractionValue(named: name)
        }
        /// Assert the payment fields are filled in
        for name in Constants.requiredExtractions {
            XCTAssertFalse(values[name, default: ""].isEmpty,
                           "Expected '\(name)' to be filled in for a regular invoice.")
        }
        XCTAssertTrue(Constants.referenceExtractions.contains { !values[$0, default: ""].isEmpty },
                      "Expected the reference to be filled in under one of \(Constants.referenceExtractions).")
        attachScreenshot(named: "credit-note-scan-flag-off-summary")
    }

    func testScannedCreditNoteProcessedNormallyWhenSdkFlagOff() throws {
        /// Turn the SDK credit note hint flag OFF (it is ON by default)
        disableCreditNoteSdkFlag()
        scanDocumentWithCameraAndAwaitAnalysis(imageName: TestFixtures.Camera.creditNote)
        /// Anchor on the Transfer Summary first. A warning sheet would block the summary, so
        /// a shown warning fails in the helper; the check below covers a late sheet.
        passTransactionDocsAlertAndAssertSummary()
        XCTAssertFalse(creditNoteWarningScreen.title.exists,
                       "Credit Note Warning must not appear for a scanned credit note with the SDK flag OFF.")
        /// With the flag OFF the amount is not stripped. Reading the row also proves this is
        /// the Transfer Summary and not another screen that happens to show cells.
        let amountValue = transactionSummaryScreen.extractionValue(named: Constants.amountExtraction)
        XCTAssertFalse(amountValue.isEmpty,
                       "Expected amountToPay to stay filled for a credit note processed with the SDK flag OFF.")
        attachScreenshot(named: "credit-note-scan-flag-off-credit-note-summary")
    }
}
