//
//  GiniFraudSkontoMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud + Skonto interaction — mock serves a QR-vs-printed signal plus a
 Skonto discount group, so the fraud gate fires before the Skonto screen.
 */
class GiniFraudSkontoMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    /** Standard fraud-skonto launch — shared by every test. */
    private func launchSkontoFraud() {
        launchFraudMock(scenario: "fraudQRPrintedWithSkonto",
                        clientConfig: "fraudSignalsEnabled=true,skontoEnabled=true")
    }

    /** Continues through the fraud warning picking `rowToSelect` on the sheet. */
    private func proceedThroughFraudWarning(selecting: XCUIElement) {
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for the Skonto scenario.")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open.")
        selecting.tap()
        ibanSelectionScreen.continueButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "IBAN selection sheet stayed open after Continue.")
    }

    // MARK: - Reaches Skonto after the warning

    /**
     After the user picks an IBAN on the fraud warning, the flow continues to
     the Skonto screen (not the Transfer Summary) because the extractions
     include Skonto discount terms.
     */
    func testFraudWarningThenSkontoReachesSkontoScreen() {
        launchSkontoFraud()
        runFraudMockFlow()
        proceedThroughFraudWarning(selecting: ibanSelectionScreen.printedRow)
        XCTAssertTrue(skontoScreen.proceedButton.waitForExistence(timeout: 15),
                      "Skonto screen did not appear after the fraud warning.")
    }

    /**
     Cancelling from the fraud warning when Skonto is present dismisses the
     entire SDK session — the flow must not land on the Skonto screen.
     */
    func testFraudWarningCancelFromSkontoFlowDismissesEntireSession() {
        launchSkontoFraud()
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        fraudWarningScreen.cancelTransferButton.tap()

        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Fraud warning stayed on screen after Cancel transfer.")
        XCTAssertFalse(skontoScreen.proceedButton.waitForExistence(timeout: 3),
                       "Skonto screen must not appear after cancelling the fraud warning.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear.")
    }

    // MARK: - Feedback from the Skonto flow

    /**
     Pick the printed IBAN on the fraud sheet, then confirm the Skonto screen:
     feedback must carry the printed IBAN, matching the user's choice.
     */
    func testSkontoFeedbackPrintedIBANChosen() {
        launchSkontoFraud()
        runFraudMockFlow()
        proceedThroughFraudWarning(selecting: ibanSelectionScreen.printedRow)
        XCTAssertTrue(skontoScreen.proceedButton.waitForExistence(timeout: 15),
                      "Skonto screen did not appear after the fraud warning.")
        skontoScreen.proceedButton.tap()

        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        transactionSummaryScreen.assertExtractionsAreDisplayed()
        transactionSummaryScreen.tapDoneButton()

        let predicate = NSPredicate(format: "identifier BEGINSWITH 'uitest.feedback.' AND identifier CONTAINS[c] %@",
                                    "iban=\(UITestFraudFixture.printedIBAN)")
        XCTAssertTrue(app.descendants(matching: .any).matching(predicate).firstMatch.waitForExistence(timeout: 10),
                      "Expected feedback iban = printed IBAN after Skonto flow.")
    }

    /** Same journey, but pick the QR IBAN on the fraud sheet. */
    func testSkontoFeedbackQRIBANChosen() {
        launchSkontoFraud()
        runFraudMockFlow()
        proceedThroughFraudWarning(selecting: ibanSelectionScreen.qrRow)
        XCTAssertTrue(skontoScreen.proceedButton.waitForExistence(timeout: 15),
                      "Skonto screen did not appear after the fraud warning.")
        skontoScreen.proceedButton.tap()

        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }
        transactionSummaryScreen.assertExtractionsAreDisplayed()
        transactionSummaryScreen.tapDoneButton()

        let predicate = NSPredicate(format: "identifier BEGINSWITH 'uitest.feedback.' AND identifier CONTAINS[c] %@",
                                    "iban=\(UITestFraudFixture.qrIBAN)")
        XCTAssertTrue(app.descendants(matching: .any).matching(predicate).firstMatch.waitForExistence(timeout: 10),
                      "Expected feedback iban = QR IBAN after Skonto flow.")
    }
}
