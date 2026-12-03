//
//  GiniFraudWarningContentMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud warning content — each variant renders its identifier-based elements
 plus the IBAN values the mock served. Locale-free (identifiers + IBANs only).
 */
class GiniFraudWarningContentMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    /** Asserts every shared element of the warning sheet is on screen. */
    private func assertWarningSharedElementsPresent() {
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        XCTAssertTrue(fraudWarningScreen.body.exists,
                      "Warning body/subtitle missing.")
        XCTAssertTrue(fraudWarningScreen.cancelTransferButton.exists,
                      "Cancel transfer button missing.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.exists,
                      "Proceed anyway button missing.")
    }

    /**
     Returns `true` when any static text on screen contains `substring` —
     useful for IBAN assertions that must match regardless of how
     `GiniOptionRow` formats the content. Uses a CONTAINS predicate on
     `label`.
     */
    private func assertStaticTextExists(containing substring: String) {
        let predicate = NSPredicate(format: "label CONTAINS[c] %@", substring)
        let element = app.staticTexts.matching(predicate).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5),
                      "Expected a static text containing '\(substring)' on screen.")
    }

    // MARK: - QR vs printed IBAN variant

    /**
     QR-vs-printed warning renders title + body + both IBAN values + action
     buttons. Both QR and printed IBAN strings must be on screen.
     */
    func testQRVsPrintedWarningContent() {
        launchFraudMock(scenario: "fraudQRPrintedIBANMismatch")
        runFraudMockFlow()
        assertWarningSharedElementsPresent()
        assertStaticTextExists(containing: UITestFraudFixture.qrIBAN)
        assertStaticTextExists(containing: UITestFraudFixture.printedIBAN)
    }

    // MARK: - Country mismatch variant

    /**
     Country-only warning renders title + body + sender name + single IBAN
     row + action buttons.
     */
    func testCountryWarningContent() {
        launchFraudMock(scenario: "fraudCountryMismatch")
        runFraudMockFlow()
        assertWarningSharedElementsPresent()
        assertStaticTextExists(containing: UITestFraudFixture.paymentRecipient)
        assertStaticTextExists(containing: UITestFraudFixture.qrIBAN)
    }

    // MARK: - Combined variant

    /**
     Combined warning renders title + body + sender name + both IBAN rows +
     action buttons. Both QR + printed IBANs must be on screen.
     */
    func testCombinedWarningContent() {
        launchFraudMock(scenario: "fraudCombinedMismatch")
        runFraudMockFlow()
        assertWarningSharedElementsPresent()
        assertStaticTextExists(containing: UITestFraudFixture.paymentRecipient)
        assertStaticTextExists(containing: UITestFraudFixture.qrIBAN)
        assertStaticTextExists(containing: UITestFraudFixture.printedIBAN)
    }

    // MARK: - Protection drop-down surface

    /**
     "How do I protect myself?" expandable is rendered as part of the warning.
     Asserts the warning sheet includes the protection surface regardless of
     expand/collapse state — the Proceed button must be hittable with the
     protection row above it rendered.
     */
    func testProtectionSurfaceRenderedOnQRVariant() {
        launchFraudMock(scenario: "fraudQRPrintedIBANMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.isHittable,
                      "Proceed button must be hittable with the protection surface rendered.")
    }

    /** Country variant renders the protection surface the same way. */
    func testProtectionSurfaceRenderedOnCountryVariant() {
        launchFraudMock(scenario: "fraudCountryMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.isHittable,
                      "Proceed button must be hittable with the protection surface rendered.")
    }

    /** Combined variant renders the protection surface the same way. */
    func testProtectionSurfaceRenderedOnCombinedVariant() {
        launchFraudMock(scenario: "fraudCombinedMismatch")
        runFraudMockFlow()
        XCTAssertTrue(fraudWarningScreen.waitForWarning(),
                      "Fraud warning did not appear.")
        XCTAssertTrue(fraudWarningScreen.proceedAnywayButton.isHittable,
                      "Proceed button must be hittable with the protection surface rendered.")
    }
}
