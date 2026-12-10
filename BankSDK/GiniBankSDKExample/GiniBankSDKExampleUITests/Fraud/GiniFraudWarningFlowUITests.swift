//
//  GiniFraudWarningFlowUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud prevention warning end-to-end tests (PP-3969).

 Mirrors the Android `FraudWarning*Tests` coverage (PP-3970) in the iOS
 real-backend style: each test uploads a hand-crafted invoice through the
 Files picker, waits for analysis, and asserts the SDK surfaces the right
 fraud warning variant and routes the flow correctly.

 ## Prerequisites

 - Real-backend run — the fraud signals (`QR_PRINTED_IBAN_MISMATCH`,
   `IBAN_COUNTRY_MISMATCH`) are produced by the Gini backend during analysis.
   Needs `TEST_CLIENT_ID` and `TEST_CLIENT_SECRET` in the app's `Credentials.plist`.
 - Backend client-configuration flag `fraudSignalsEnabled` must be on for the
   test client — otherwise `FraudWarningIBANResolver.resolve` short-circuits
   to `nil` and no warning ever appears.
 - Fraud PDFs copied into `TestSamples/TestSamplesForBS/` and uploaded to
   BrowserStack via `Scripts/bs_run_fraud.sh`:
   - `fraud_qr_iban_mismatch.pdf` — QR vs printed IBAN variant
   - `fraud_country_mismatch.pdf` — IBAN country mismatch variant
   - `fraud_combined_mismatch.pdf` — combined variant
 */
class GiniFraudWarningFlowUITests: GiniBankSDKExampleUITests {

    /**
     Opens the photo-payment flow, imports a Files-picker PDF, and waits for
     the analysis to progress far enough that either the fraud warning or an
     equivalent terminal surface is visible.
     - Parameter fileName: Fixture name from `TestFixtures.Files`.
     */
    private func openFraudInvoice(fileName: String) {
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: fileName)
        /// Open button appears on some iOS versions/flows; safe to skip if absent.
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
        waitForAnalysisIfNeeded()
    }

    /**
     Taps through the Transaction Docs sheet when present, then asserts that
     the Transfer Summary screen is reached. Only safe for invoices whose
     post-analysis routing lands on the Summary directly — e.g. the
     country-only fraud variant. Invoices with line items (Return Assistant)
     or Skonto terms route to those feature screens instead and must not
     call this helper. For those, assert on the Fraud warning dismissal
     itself as the end state.
     */
    private func finishOnTransactionSummary() {
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        transactionSummaryScreen.assertExtractionsAreDisplayed()
    }

    // MARK: - QR vs printed IBAN variant

    /**
     QR-vs-printed IBAN mismatch — the warning must appear, "Proceed anyway"
     must open the IBAN selection sheet (two IBANs to pick from), and
     continuing with the printed IBAN must lead to the Transfer Summary.
     */
    func testFraudQRIBANMismatchWarningIsShownAndProceedOpensSelectionSheet() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudQRIBANMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the QR-vs-printed IBAN invoice.")
        XCTAssertTrue(fraudWarningScreen.body.exists,
                      "Warning body/subtitle is missing on the QR-vs-printed variant.")

        fraudWarningScreen.proceedAnywayButton.tap()

        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after tapping Proceed anyway.")

        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()

        /// This fraud fixture has line items, so the SDK routes to the Return Assistant after
        /// the warning. Asserting on sheet dismissal is enough proof that the warning flow
        /// completed — a Transfer Summary assertion here would couple the test to the RA flag.
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "IBAN selection sheet stayed open after Continue.")
    }

    /**
     Same QR-vs-printed invoice, but picking the QR IBAN on the selection
     sheet. Covers the alternate branch of the choice.
     */
    func testFraudQRIBANMismatchProceedWithQRSelection() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudQRIBANMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the QR-vs-printed IBAN invoice.")
        fraudWarningScreen.proceedAnywayButton.tap()

        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after tapping Proceed anyway.")

        ibanSelectionScreen.qrRow.tap()
        ibanSelectionScreen.continueButton.tap()

        /// Same Return-Assistant-triggering fixture as the sibling test — see note there.
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "IBAN selection sheet stayed open after Continue.")
    }

    // MARK: - Country mismatch variant

    /**
     IBAN country mismatch — the warning must appear with the country-only
     variant (a single IBAN row). "Proceed anyway" must NOT open the IBAN
     selection sheet; the flow goes straight to the Transfer Summary.
     */
    func testFraudCountryMismatchWarningIsShownAndProceedSkipsSelectionSheet() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudCountryMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the IBAN country mismatch invoice.")
        XCTAssertTrue(fraudWarningScreen.body.exists,
                      "Warning body/subtitle is missing on the country-only variant.")

        fraudWarningScreen.proceedAnywayButton.tap()

        XCTAssertFalse(ibanSelectionScreen.waitForSheet(timeout: 2),
                       "IBAN selection sheet must not appear for the country-only variant.")
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Fraud warning stayed on screen after Proceed anyway.")
        /// Country-only fixture has no line items / Skonto, so the flow lands on the Transfer Summary directly.
        finishOnTransactionSummary()
    }

    // MARK: - Combined variant

    /**
     Combined QR + country mismatch — the warning must appear with the
     combined variant, "Proceed anyway" must open the IBAN selection sheet,
     and picking an IBAN must lead to the Transfer Summary.
     */
    func testFraudCombinedWarningIsShownAndProceedOpensSelectionSheet() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudCombinedMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the combined (QR + country) invoice.")
        XCTAssertTrue(fraudWarningScreen.body.exists,
                      "Warning body/subtitle is missing on the combined variant.")

        fraudWarningScreen.proceedAnywayButton.tap()

        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after tapping Proceed anyway.")

        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()

        /// Combined fixture may route through downstream feature screens (Return Assistant /
        /// Skonto) depending on backend extractions — asserting on sheet dismissal is enough.
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "IBAN selection sheet stayed open after Continue.")
    }

    // MARK: - Cancel + no-selection paths

    /**
     "Cancel transfer" on the warning sheet must dismiss the SDK and return
     to the example app's main screen. Asserted against the QR-vs-printed
     variant, since the Cancel path is shared across variants.
     */
    func testFraudWarningCancelTransferDismissesFlow() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudQRIBANMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the QR-vs-printed IBAN invoice.")
        fraudWarningScreen.cancelTransferButton.tap()

        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Fraud warning stayed on screen after Cancel transfer.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear after cancelling the fraud warning.")
    }

    /**
     On the IBAN selection sheet, tapping Continue without picking a row must
     reveal the inline validation line and leave the sheet open so the user
     can respond.
     */
    func testFraudIBANSelectionContinueWithoutSelectionShowsValidation() {
        openFraudInvoice(fileName: TestFixtures.Files.fraudQRIBANMismatch)

        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the QR-vs-printed IBAN invoice.")
        fraudWarningScreen.proceedAnywayButton.tap()

        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after tapping Proceed anyway.")

        ibanSelectionScreen.continueButton.tap()

        XCTAssertTrue(ibanSelectionScreen.validationError.waitForExistence(timeout: 3),
                      "Validation message did not appear after Continue with no selection.")
        XCTAssertTrue(ibanSelectionScreen.title.exists,
                      "IBAN selection sheet must stay open after a failed Continue.")
    }

    // MARK: - SDK-flag off (negative path)

    /**
     With the integrator-facing `fraudWarningEnabled` SDK flag turned off in
     the example app's Settings, uploading a fraud invoice must NOT show the
     warning. Waits for any of the post-analysis success surfaces (Return
     Assistant, Transfer Summary, Transaction Docs) before asserting warning
     absence — without this the test also passes when backend auth or
     analysis itself fails, which is not what the acceptance criterion
     covers.
     */
    func testFraudWarningNotShownWhenSdkFlagDisabled() {
        mainScreen.configurationButton.tap()
        settingScreen.setSwitch(nextTo: settingScreen.fraudWarningCellText, enabled: false)
        settingScreen.closeButton.tap()
        /// Anchor on the main screen so slow dismiss animations (BrowserStack devices)
        /// cannot race the next step.
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5),
                      "Main screen did not reappear after closing the settings screen.")

        openFraudInvoice(fileName: TestFixtures.Files.fraudQRIBANMismatch)

        /// The fixture's extracted fields can land on any of RA, Transfer Summary,
        /// or Transaction Docs — wait for any one of them before asserting the
        /// warning is absent. An analysis error or auth failure doesn't match any
        /// of these, so a silent backend failure now fails loudly here instead of
        /// slipping through the "no warning" assertion below.
        let successSurfaces: [XCUIElement] = [
            transactionSummaryScreen.doneButton,
            returnAssistantScreen.digitalInvoiceTitleText,
            transactionDocsScreen.onlyForThisTransaction
        ]
        let existsPredicate = NSPredicate(format: "exists == true")
        let expectations = successSurfaces.map {
            XCTNSPredicateExpectation(predicate: existsPredicate, object: $0)
        }
        let result = XCTWaiter().wait(for: expectations, timeout: 60)
        XCTAssertNotEqual(result, .timedOut,
                          "Analysis did not reach a post-analysis success surface — " +
                          "cannot distinguish 'no warning' from 'analysis failed'.")

        XCTAssertFalse(fraudWarningScreen.title.exists,
                       "Fraud warning must not appear when the SDK flag is disabled.")
    }
}
