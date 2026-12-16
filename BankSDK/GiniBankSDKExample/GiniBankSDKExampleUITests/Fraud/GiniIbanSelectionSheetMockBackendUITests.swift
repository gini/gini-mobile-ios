//
//  GiniIbanSelectionSheetMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 IBAN selection sheet — deterministic printed-IBAN list via `UITestMockBackend`.
 */
class GiniIbanSelectionSheetMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    private func reachSelectionSheet(scenario: String) {
        launchFraudMock(scenario: scenario)
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for scenario \(scenario).")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open after Proceed anyway.")
    }

    // MARK: - Content

    /** QR-variant sheet lists the QR IBAN + the single printed IBAN. */
    func testSelectionContentQRVsPrinted() {
        reachSelectionSheet(scenario: "fraudQRPrintedIBANMismatch")
        XCTAssertTrue(ibanSelectionScreen.qrRow.exists,
                      "QR row missing from the selection sheet.")
        XCTAssertTrue(ibanSelectionScreen.printedRow.exists,
                      "Printed row missing from the selection sheet.")
    }

    /** Combined variant has the same two-IBAN sheet. */
    func testSelectionContentCombined() {
        reachSelectionSheet(scenario: "fraudCombinedMismatch")
        XCTAssertTrue(ibanSelectionScreen.qrRow.exists,
                      "QR row missing from the selection sheet.")
        XCTAssertTrue(ibanSelectionScreen.printedRow.exists,
                      "Printed row missing from the selection sheet.")
    }

    // MARK: - Dismissal

    /**
     Swiping the IBAN selection sheet down closes the sheet but leaves the
     underlying fraud warning on screen.
     */
    func testSwipeDownOnSheetClosesOnlySelection() {
        reachSelectionSheet(scenario: "fraudQRPrintedIBANMismatch")
        let start = ibanSelectionScreen.title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.1, thenDragTo: end)

        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "Selection sheet did not close on swipe-down.")
        XCTAssertTrue(fraudWarningScreen.title.waitForExistence(timeout: 5),
                      "Fraud warning must still be on screen after sheet dismissal.")
    }

    // MARK: - Validation

    /**
     Continue with no row selected reveals the inline validation line and
     keeps the sheet open.
     */
    func testContinueWithoutSelectionShowsValidationError() {
        reachSelectionSheet(scenario: "fraudQRPrintedIBANMismatch")
        ibanSelectionScreen.continueButton.tap()

        XCTAssertTrue(ibanSelectionScreen.validationError.waitForExistence(timeout: 3),
                      "Validation message did not appear.")
        XCTAssertTrue(ibanSelectionScreen.title.exists,
                      "Selection sheet must stay open after failed Continue.")
    }

    // MARK: - Selection

    /** Selecting the QR IBAN and continuing dismisses the sheet. */
    func testSelectQRIBANAndContinueCapturesFeedback() {
        reachSelectionSheet(scenario: "fraudQRPrintedIBANMismatch")
        ibanSelectionScreen.qrRow.tap()
        ibanSelectionScreen.continueButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "Sheet stayed open after Continue with selection.")
    }

    /** Selecting the printed IBAN and continuing dismisses the sheet. */
    func testSelectPrintedIBANAndContinueCapturesFeedback() {
        reachSelectionSheet(scenario: "fraudQRPrintedIBANMismatch")
        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "Sheet stayed open after Continue with selection.")
    }
}
