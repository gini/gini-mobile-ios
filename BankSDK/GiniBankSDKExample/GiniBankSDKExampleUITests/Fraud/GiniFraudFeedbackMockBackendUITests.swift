//
//  GiniFraudFeedbackMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud warning feedback — asserts the `iban` the SDK sends via
 `sendFeedback(...)` matches the IBAN the user picked on the warning sheet.
 Reads `UITestFeedbackCapture` markers by identifier prefix.
 */
class GiniFraudFeedbackMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    /**
     Taps through to the Transfer Summary screen then sends the transfer via
     "Done" — this triggers `sendFeedback(...)`, which the mock intercepts.
     */
    private func sendTransferToCaptureFeedback() {
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        transactionSummaryScreen.assertExtractionsAreDisplayed()
        transactionSummaryScreen.tapDoneButton()
    }

    /**
     Waits for a feedback marker whose identifier starts with
     `uitest.feedback.` and contains `fragment`.
     */
    private func waitForFeedbackMarker(containing fragment: String,
                                       timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'uitest.feedback.' AND identifier CONTAINS[c] %@", fragment)
        let element = app.descendants(matching: .any).matching(predicate).firstMatch
        return element.waitForExistence(timeout: timeout)
    }

    // MARK: - QR vs printed IBAN variant

    /**
     Pick the printed IBAN on the QR-vs-printed sheet: feedback must contain
     the printed IBAN as the final `iban` extraction.
     */
    func testQRVsPrintedPrintedIBANChosenSendsCorrectFeedback() {
        launchFraudMock(scenario: "fraudQRPrintedIBANMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet())
        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()

        sendTransferToCaptureFeedback()

        XCTAssertTrue(waitForFeedbackMarker(containing: "iban=\(UITestFraudFixture.printedIBAN)"),
                      "Expected feedback iban = printed IBAN.")
    }

    /** Pick the QR IBAN: feedback carries the QR IBAN as the final value. */
    func testQRVsPrintedQRIBANChosenSendsCorrectFeedback() {
        launchFraudMock(scenario: "fraudQRPrintedIBANMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet())
        ibanSelectionScreen.qrRow.tap()
        ibanSelectionScreen.continueButton.tap()

        sendTransferToCaptureFeedback()

        XCTAssertTrue(waitForFeedbackMarker(containing: "iban=\(UITestFraudFixture.qrIBAN)"),
                      "Expected feedback iban = QR IBAN.")
    }

    // MARK: - Combined variant

    /**
     Combined variant, pick the printed IBAN: feedback carries printed IBAN.
     */
    func testCombinedPrintedIBANChosenSendsCorrectFeedback() {
        launchFraudMock(scenario: "fraudCombinedMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet())
        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()

        sendTransferToCaptureFeedback()

        XCTAssertTrue(waitForFeedbackMarker(containing: "iban=\(UITestFraudFixture.printedIBAN)"),
                      "Expected feedback iban = printed IBAN on combined variant.")
    }

    // MARK: - Country variant

    /**
     Country-only variant: Proceed hands off directly with the extracted
     IBAN (no picker). Feedback must carry the country-mismatched IBAN
     unchanged.
     */
    func testCountryProceedAnywaySendsOriginalIBANFeedback() {
        launchFraudMock(scenario: "fraudCountryMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        fraudWarningScreen.proceedAnywayButton.tap()

        sendTransferToCaptureFeedback()

        XCTAssertTrue(waitForFeedbackMarker(containing: "iban=\(UITestFraudFixture.qrIBAN)"),
                      "Expected feedback iban = country-variant IBAN.")
    }
}
