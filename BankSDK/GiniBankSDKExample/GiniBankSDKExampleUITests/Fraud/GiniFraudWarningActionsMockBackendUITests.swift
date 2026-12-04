//
//  GiniFraudWarningActionsMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud warning action buttons across all three variants. Covers what the
 real-backend class can't reach deterministically — Cancel on Country /
 Combined, Proceed on every variant, and that pan-down does not dismiss.
 */
class GiniFraudWarningActionsMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    private func reachWarning(scenario: String) {
        launchFraudMock(scenario: scenario)
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for scenario \(scenario).")
    }

    // MARK: - Cancel (all variants)

    func testCancelTransferOnQRVariant() {
        reachWarning(scenario: "fraudQRPrintedIBANMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel transfer.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear.")
    }

    func testCancelTransferOnCountryVariant() {
        reachWarning(scenario: "fraudCountryMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel transfer.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear.")
    }

    func testCancelTransferOnCombinedVariant() {
        reachWarning(scenario: "fraudCombinedMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel transfer.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear.")
    }

    // MARK: - Proceed (all variants)

    func testProceedAnywayOnQRVariantOpensSelection() {
        reachWarning(scenario: "fraudQRPrintedIBANMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after Proceed anyway.")
    }

    /**
     Country variant — Proceed must NOT open the sheet (single IBAN, nothing
     to pick). Warning dismisses directly.
     */
    func testProceedAnywayOnCountryVariantGoesToTransferSummary() {
        reachWarning(scenario: "fraudCountryMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertFalse(ibanSelectionScreen.waitForSheet(timeout: 2),
                       "IBAN selection sheet must not appear on country-only variant.")
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Proceed anyway.")
    }

    func testProceedAnywayOnCombinedVariantOpensSelection() {
        reachWarning(scenario: "fraudCombinedMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after Proceed anyway.")
    }

    // MARK: - Non-dismiss gestures

    /**
     Tapping outside the warning must not dismiss it — fraud warning is a
     non-dismissable modal.
     */
    func testTappingOutsideWarningDoesNotDismiss() {
        reachWarning(scenario: "fraudQRPrintedIBANMismatch")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()

        XCTAssertFalse(fraudWarningScreen.waitForWarningToDisappear(timeout: 3),
                       "Warning must stay open after an outside tap.")
        XCTAssertTrue(fraudWarningScreen.title.exists,
                      "Warning title must still be on screen after an outside tap.")
    }

    /**
     Swiping down on the warning sheet must not dismiss it — the SwiftUI
     sheet disables gesture-based dismissal for fraud.
     */
    func testSwipeDownOnWarningDoesNotDismiss() {
        reachWarning(scenario: "fraudQRPrintedIBANMismatch")
        let start = fraudWarningScreen.title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.1, thenDragTo: end)

        XCTAssertFalse(fraudWarningScreen.waitForWarningToDisappear(timeout: 3),
                       "Warning must stay open after a swipe-down gesture.")
    }
}
