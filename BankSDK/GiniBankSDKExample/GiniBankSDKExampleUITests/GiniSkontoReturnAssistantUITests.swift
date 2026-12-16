//
//  GiniSkontoReturnAssistantUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Xray "QAlity imported test cases / Skonto + RA" — the cases that run against the real
 Gini API. The date edge cases need a Skonto due date relative to today and live in
 `GiniSkontoReturnAssistantMockBackendUITests`.

 Fixture: `TestFixtures.Files.raSkontoValid2028`; the values it extracts are in `Fixture`.
 */
class GiniSkontoReturnAssistantUITests: GiniBankSDKExampleUITests {

    /**
     What the real API extracts from `TestFixtures.Files.raSkontoValid2028`.
     */
    private enum Fixture {
        static let percent = 3
        static let amountToPay = "105.20"
        static let amountAfterSkonto = "102.04"
        static let savedAmount = "3.16"
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        try super.tearDownWithError()
    }

    // MARK: - Tests

    /**
     RA screen with an active Skonto: switch on, saved amount, Edit enabled,
     footer with percentage badge, savings and the total after Skonto.
     */
    func testActiveSkontoRowOnReturnAssistantScreen() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        XCTAssertTrue(returnAssistantScreen.isSkontoRowSwitchOn, "Skonto switch should start on.")
        XCTAssertTrue(returnAssistantScreen.isSkontoSavedAmountVisible(Fixture.savedAmount),
                      "Row should show -\(Fixture.savedAmount) EUR.")
        XCTAssertTrue(returnAssistantScreen.skontoRowEditButton.isEnabled, "Edit should be enabled while Skonto is on.")
        XCTAssertTrue(returnAssistantScreen.footerSkontoBadge(percent: Fixture.percent).exists,
                      "Footer should show the \(Fixture.percent)% Skonto badge.")
        XCTAssertTrue(returnAssistantScreen.footerSavings(amount: Fixture.savedAmount).exists,
                      "Footer should show the saved amount.")
        XCTAssertTrue(returnAssistantScreen.footerTotal(amount: Fixture.amountAfterSkonto).exists,
                      "Footer total should be the amount after Skonto.")
    }

    /**
     After switching Skonto off: amount hidden, normal info text, Edit disabled,
     footer Skonto texts gone and the total back to the full amount.
     */
    func testSkontoRowAfterSwitchingOff() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        returnAssistantScreen.skontoRowSwitch.tap()

        XCTAssertFalse(returnAssistantScreen.isSkontoRowSwitchOn, "Skonto switch should be off after tapping it.")
        let infoPattern = skontoScreen.infoMessagePattern(.normal, percent: Fixture.percent)
        XCTAssertTrue(returnAssistantScreen.skontoRowText(matching: infoPattern).waitForExistence(timeout: 5),
                      "Row should show the normal Skonto info text.")
        XCTAssertFalse(returnAssistantScreen.isSkontoSavedAmountVisible(Fixture.savedAmount),
                       "Saved amount should be hidden while Skonto is off.")
        XCTAssertFalse(returnAssistantScreen.skontoRowEditButton.isEnabled,
                       "Edit should be disabled while Skonto is off.")
        XCTAssertTrue(returnAssistantScreen.footerSkontoBadge().waitForNonExistence(timeout: 5),
                      "Footer Skonto badge should disappear.")
        XCTAssertFalse(returnAssistantScreen.footerSavings().exists, "Footer savings text should disappear.")
        XCTAssertTrue(returnAssistantScreen.footerTotal(amount: Fixture.amountToPay).exists,
                      "Footer total should be the full amount.")
    }

    /**
     Edit in the Skonto row opens the Skonto screen with the RA back button,
     Help, the invoice preview row, the active discount section, the info text and the
     final amount.
     */
    func testSkontoScreenOpenedFromReturnAssistant() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        returnAssistantScreen.skontoRowEditButton.tap()

        XCTAssertTrue(skontoScreen.navigationBar.waitForExistence(timeout: 10), "Skonto screen should open.")
        XCTAssertTrue(skontoScreen.backToDigitalInvoiceButton.exists,
                      "Back button to the Digital invoice screen expected.")
        XCTAssertTrue(skontoScreen.helpButton.exists, "Help button expected.")
        XCTAssertTrue(skontoScreen.invoicePreviewTitle.exists, "Invoice preview title expected.")
        XCTAssertTrue(skontoScreen.invoicePreviewSubtitle.exists, "Invoice preview 'tap to view' expected.")
        XCTAssertTrue(skontoScreen.withDiscountTitle.exists, "'With Skonto discount' section expected.")
        XCTAssertTrue(skontoScreen.activeStatus.exists, "Discount should be marked active.")
        let infoPattern = skontoScreen.infoMessagePattern(.normal, percent: Fixture.percent)
        XCTAssertTrue(skontoScreen.infoBanner(matching: infoPattern).exists,
                      "Normal Skonto info text with \(Fixture.percent)% expected.")
        XCTAssertTrue(skontoScreen.finalAmountSummary(amount: Fixture.amountAfterSkonto).exists,
                      "Final amount should be \(Fixture.amountAfterSkonto).")

        skontoScreen.backToDigitalInvoiceButton.tap()
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 5),
                      "Back should return to the Digital invoice screen.")
    }

    /**
     Skonto off in the configuration: the RA screen has no Skonto row and no
     footer Skonto texts, in portrait and landscape.
     */
    func testSkontoOffHidesSkontoOnReturnAssistantScreen() {
        openReturnAssistantScreen(returnAssistant: true, skonto: false, expectSkontoRow: false)

        assertNoSkontoOnReturnAssistantScreen(orientation: "portrait")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 5),
                      "Digital invoice screen should stay after rotating.")
        assertNoSkontoOnReturnAssistantScreen(orientation: "landscape")
    }

    /**
     RA and Skonto off in the configuration: the flow ends on the extraction
     (transaction summary) screen, never on the RA or Skonto screen, in portrait and
     landscape. The payment due / schedule hints are off too: with RA and Skonto off the
     fixture's due date would show their bottom sheet, which blocks the flow.
     */
    func testSkontoAndReturnAssistantOffOpensExtractionScreen() {
        configureFeatures(returnAssistant: false, skonto: false, paymentHints: false)
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.raSkontoValid2028)
        if transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 10) {
            transactionDocsScreen.onlyForThisTransaction.tap()
        }

        assertTransactionSummaryScreen(orientation: "portrait")
        assertNeitherReturnAssistantNorSkontoScreen(orientation: "portrait")

        XCUIDevice.shared.orientation = .landscapeLeft
        assertTransactionSummaryScreen(orientation: "landscape")
        assertNeitherReturnAssistantNorSkontoScreen(orientation: "landscape")
    }

    // MARK: - Journeys

    /**
     Sets the feature switches in Settings and returns to the main screen.
     */
    private func configureFeatures(returnAssistant: Bool,
                                   skonto: Bool,
                                   paymentHints: Bool? = nil) {
        mainScreen.configurationButton.tap()
        settingScreen.setSwitch(settingScreen.returnAssistantSwitch, enabled: returnAssistant)
        settingScreen.setSwitch(settingScreen.skontoSwitch, enabled: skonto)
        if let paymentHints {
            settingScreen.setPaymentHintFlags(dueDate: paymentHints, schedule: paymentHints)
        }
        settingScreen.closeButton.tap()
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5),
                      "Main screen did not reappear after closing the settings screen.")
    }

    /**
     Uploads the fixture, dismisses the RA onboarding and waits for the Digital invoice
     screen. Fails with the likely cause when the screen or the Skonto row is missing.
     */
    private func openReturnAssistantScreen(returnAssistant: Bool,
                                           skonto: Bool,
                                           expectSkontoRow: Bool = true) {
        configureFeatures(returnAssistant: returnAssistant, skonto: skonto)
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.raSkontoValid2028)

        guard returnAssistantScreen.getStartedButton.waitForExistence(timeout: 60) else {
            XCTFail(skontoScreen.navigationBar.exists
                    ? "The Skonto screen opened instead — the API returned no line items."
                    : "The Return Assistant onboarding never appeared.")
            return
        }
        returnAssistantScreen.getStartedButton.tap()
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 10),
                      "Digital invoice screen expected.")
        if expectSkontoRow {
            XCTAssertTrue(returnAssistantScreen.skontoRow.waitForExistence(timeout: 5),
                          "Digital invoice screen has no Skonto row — the API returned no skontoDiscounts.")
        }
    }

    // MARK: - Assertions

    private func assertNoSkontoOnReturnAssistantScreen(orientation: String) {
        XCTAssertFalse(returnAssistantScreen.skontoRow.exists, "No Skonto row expected in \(orientation).")
        XCTAssertFalse(returnAssistantScreen.footerSkontoBadge().exists,
                       "No footer Skonto badge expected in \(orientation).")
        XCTAssertFalse(returnAssistantScreen.footerSavings().exists,
                       "No footer savings text expected in \(orientation).")
    }

    /**
     Asserts that the transaction summary screen is shown: its "Done" button and the
     `amountToPay` extraction row. Any table cell alone could also come from another screen.
     */
    private func assertTransactionSummaryScreen(orientation: String) {
        XCTAssertTrue(transactionSummaryScreen.doneButton.waitForExistence(timeout: 30),
                      "Transaction summary 'Done' button expected in \(orientation).")
        XCTAssertTrue(transactionSummaryScreen.extractionRow(named: "amountToPay").exists,
                      "Transaction summary 'amountToPay' row expected in \(orientation).")
    }

    private func assertNeitherReturnAssistantNorSkontoScreen(orientation: String) {
        XCTAssertFalse(returnAssistantScreen.digitalInvoiceTitleText.exists,
                       "Digital invoice screen must not appear in \(orientation).")
        XCTAssertFalse(skontoScreen.navigationBar.exists,
                       "Skonto screen must not appear in \(orientation).")
    }
}
