//
//  GiniFraudWarningLandscapeMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud warning in landscape — rotates before the warning renders and
 verifies the warning + sheet still render and respond. Dark mode is covered
 by the manual Xray cases, not here.
 */
class GiniFraudWarningLandscapeMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    override func tearDownWithError() throws {
        /// Return to portrait so a following test class (if run in-session)
        /// isn't surprised. On BrowserStack each test gets a fresh runner.
        XCUIDevice.shared.orientation = .portrait
        try super.tearDownWithError()
    }

    // MARK: - Helpers

    /**
     Drives the full mock flow in **portrait** (the Files picker in landscape
     doesn't reliably scroll to `test_image`), then flips the device to
     landscape just before the fraud warning renders — which is the surface
     under test.
     */
    private func reachWarningInLandscape(scenario: String) {
        XCUIDevice.shared.orientation = .portrait
        launchFraudMock(scenario: scenario)
        runFraudMockFlow()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear for scenario \(scenario) in landscape.")
    }

    // MARK: - Warning content in landscape

    /** QR variant renders in landscape; title + both buttons are on screen. */
    func testLandscapeQRWarningContent() {
        reachWarningInLandscape(scenario: "fraudQRPrintedIBANMismatch")
        /// `.exists` over `.isHittable` — orientation still settling; the
        /// sibling Cancel / Proceed landscape tests prove hittability.
        XCTAssertTrue(fraudWarningScreen.cancelTransferButton.exists,
                      "Cancel button must be on screen in landscape.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.exists,
                      "Proceed button must be on screen in landscape.")
    }

    /** Country variant renders in landscape. */
    func testLandscapeCountryWarningContent() {
        reachWarningInLandscape(scenario: "fraudCountryMismatch")
        /// `.exists` over `.isHittable` — orientation still settling; the
        /// sibling Cancel / Proceed landscape tests prove hittability.
        XCTAssertTrue(fraudWarningScreen.cancelTransferButton.exists,
                      "Cancel button must be on screen in landscape.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.exists,
                      "Proceed button must be on screen in landscape.")
    }

    /** Combined variant renders in landscape. */
    func testLandscapeCombinedWarningContent() {
        reachWarningInLandscape(scenario: "fraudCombinedMismatch")
        /// `.exists` over `.isHittable` — orientation still settling; the
        /// sibling Cancel / Proceed landscape tests prove hittability.
        XCTAssertTrue(fraudWarningScreen.cancelTransferButton.exists,
                      "Cancel button must be on screen in landscape.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.exists,
                      "Proceed button must be on screen in landscape.")
    }

    // MARK: - Cancel (per variant) in landscape

    func testLandscapeCancelTransferOnQR() {
        reachWarningInLandscape(scenario: "fraudQRPrintedIBANMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel in landscape.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear in landscape.")
    }

    func testLandscapeCancelTransferOnCountry() {
        reachWarningInLandscape(scenario: "fraudCountryMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel in landscape.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear in landscape.")
    }

    func testLandscapeCancelTransferOnCombined() {
        reachWarningInLandscape(scenario: "fraudCombinedMismatch")
        fraudWarningScreen.cancelTransferButton.tap()
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Cancel in landscape.")
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 10),
                      "Main screen did not reappear in landscape.")
    }

    // MARK: - Proceed + selection in landscape

    func testLandscapeProceedOnQROpensSelectionSheet() {
        reachWarningInLandscape(scenario: "fraudQRPrintedIBANMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open in landscape.")
    }

    func testLandscapeProceedOnCountryGoesThrough() {
        reachWarningInLandscape(scenario: "fraudCountryMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertFalse(ibanSelectionScreen.waitForSheet(timeout: 2),
                       "IBAN sheet must not appear for country-only in landscape.")
        XCTAssertTrue(fraudWarningScreen.waitForWarningToDisappear(),
                      "Warning stayed on screen after Proceed anyway in landscape.")
    }

    func testLandscapeSelectPrintedAndContinue() {
        reachWarningInLandscape(scenario: "fraudQRPrintedIBANMismatch")
        fraudWarningScreen.proceedAnywayButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheet(),
                      "IBAN selection sheet did not open in landscape.")
        ibanSelectionScreen.printedRow.tap()
        ibanSelectionScreen.continueButton.tap()
        XCTAssertTrue(ibanSelectionScreen.waitForSheetToDisappear(),
                      "IBAN selection sheet stayed open after Continue in landscape.")
    }
}
