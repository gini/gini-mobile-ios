//
//  GiniFraudSignalsFlagMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Fraud warning negative paths — each case varies `UITestMockScenario` and/or
 the `fraudSignalsEnabled` flag and asserts no warning appears.
 Deterministic against `UITestMockBackend`.
 */
class GiniFraudSignalsFlagMockBackendUITests: GiniBankSDKExampleUITests {

    /** No default scenario — every test calls `launchFraudMock(...)` first. */
    override var additionalLaunchArguments: [String] { [] }

    // MARK: - Helpers

    /**
     Negative assertion for "no warning appears" tests. Waits a generous
     window for the warning title to appear — must stay absent.
     */
    private func assertFraudWarningDoesNotAppear() {
        XCTAssertFalse(fraudWarningScreen.title.waitForExistence(timeout: 15),
                       "Fraud warning must not appear in this scenario.")
    }

    /**
     Post-analysis success surface marker — fails the test if analysis
     did not land on one of the expected destinations. Without this, a
     silent analysis failure makes a "no warning appears" assertion pass
     for the wrong reason.
     - Returns: Immediately once any of the post-analysis success surfaces is on screen.
     */
    private func assertAnalysisReachedSuccessSurface() {
        let successSurfaces: [XCUIElement] = [
            transactionSummaryScreen.doneButton,
            returnAssistantScreen.digitalInvoiceTitleText,
            transactionDocsScreen.onlyForThisTransaction
        ]
        let predicate = NSPredicate(format: "exists == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: successSurfaces[0])
        let secondary = successSurfaces.dropFirst().map {
            XCTNSPredicateExpectation(predicate: predicate, object: $0)
        }
        let result = XCTWaiter().wait(for: [expectation] + secondary, timeout: 30)
        XCTAssertNotEqual(result, .timedOut,
                          "Analysis did not reach any post-analysis success surface " +
                          "(Transfer Summary, Return Assistant, or Transaction Docs).")
    }

    // MARK: - Scenarios

    /**
     The backend's `fraudSignalsEnabled` client-configuration flag is off,
     even though the mock serves a `QR_PRINTED_IBAN_MISMATCH` signal — the
     SDK's resolver must suppress the warning.
     */
    func testNoWarningWhenFraudSignalsFlagOff() {
        launchFraudMock(scenario: "fraudQRPrintedIBANMismatch",
                        clientConfig: "fraudSignalsEnabled=false")
        runFraudMockFlow()
        assertAnalysisReachedSuccessSurface()
        assertFraudWarningDoesNotAppear()
    }

    /**
     The mock serves a fraud signal whose `signalCode` the SDK does not
     understand — `FraudSignalMapper` must drop it and no warning appears.
     */
    func testNoWarningForUnknownSignalCode() {
        launchFraudMock(scenario: "fraudUnknownSignalCode")
        runFraudMockFlow()
        assertAnalysisReachedSuccessSurface()
        assertFraudWarningDoesNotAppear()
    }

    /**
     The mock delivers no `fraudSignals` field at all — the SDK's resolver
     must short-circuit and no warning appears, even with the backend flag on.
     */
    func testNoWarningWhenFraudSignalsAreMissing() {
        launchFraudMock(scenario: "fraudMissingSignals")
        runFraudMockFlow()
        assertAnalysisReachedSuccessSurface()
        assertFraudWarningDoesNotAppear()
    }

    /**
     An ordinary invoice with the backend flag on — no fraud signals in the
     payload — must not trigger the warning. Guards against regressions that
     would surface the warning on every document once the flag is enabled.
     */
    func testNoWarningForOrdinaryInvoiceWithFlagOn() {
        launchFraudMock(scenario: "invoice")
        runFraudMockFlow()
        assertAnalysisReachedSuccessSurface()
        assertFraudWarningDoesNotAppear()
    }

    /**
     The mock serves a `QR_PRINTED_IBAN_MISMATCH` signal but the extractions
     contain only one IBAN — the resolver must drop the signal (no printed
     IBAN to contrast against) and no warning appears.
     */
    func testNoWarningWhenQRSignalWithoutOtherPrintedIBAN() {
        launchFraudMock(scenario: "fraudQRWithoutPrinted")
        runFraudMockFlow()
        assertAnalysisReachedSuccessSurface()
        assertFraudWarningDoesNotAppear()
    }

    /**
     The analysis itself fails — the SDK surfaces its error screen, and no
     fraud warning should appear on top of it.
     */
    func testErrorScreenAndNoWarningWhenAnalysisFails() {
        launchFraudMock(scenario: "analysisError")
        runFraudMockFlow()
        XCTAssertTrue(errorScreen.enterManuallyButton.waitForExistence(timeout: 20),
                      "SDK error screen must appear when analysis fails.")
        assertFraudWarningDoesNotAppear()
    }
}
