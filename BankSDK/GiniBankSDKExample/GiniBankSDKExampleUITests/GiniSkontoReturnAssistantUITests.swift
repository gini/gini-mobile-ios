//
//  GiniSkontoReturnAssistantUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Xray "QAlity imported test cases / Skonto + RA" — the cases that run against the real
 Gini API (PP-2807, 2808, 2809, 2814, 2815). The date edge cases PP-2810 – 2813 need a
 Skonto due date relative to today and live in `GiniSkontoReturnAssistantMockBackendUITests`.

 Fixture: `ra_skonto_valid_2028.pdf` — an OTTO invoice with its date moved to 15.08.2028.
 The API drops a Skonto whose deadline has passed, so the date must stay in the future:
 refresh the fixture before mid-2028 (the same PDF is used by Android, PP-3916).
 It extracts 2 line items and a 3 % Skonto: 105.20 EUR, 102.04 EUR after Skonto.

 Mapping and iOS-vs-Xray differences: `specs/PP-3917-feature.md`.
 */
class GiniSkontoReturnAssistantUITests: GiniBankSDKExampleUITests {

    private enum Fixture {
        static let percent = 3
        static let amountToPay = "105.20"
        static let amountAfterSkonto = "102.04"
        static let savedAmount = "3.16"
    }

    private var raSkontoScreen: ReturnAssistantSkontoScreen!

    override func setUpWithError() throws {
        try super.setUpWithError()
        raSkontoScreen = ReturnAssistantSkontoScreen(app: app, locale: Locale.current.languageCode ?? "en")
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        try super.tearDownWithError()
    }

    // MARK: - Tests

    /**
     PP-2807 — RA screen with an active Skonto: switch on, saved amount, Edit enabled,
     footer with percentage badge, savings and the total after Skonto.
     */
    func testPP2807ActiveSkontoRowOnReturnAssistantScreen() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        XCTAssertTrue(raSkontoScreen.isSkontoSwitchOn, "Skonto switch should start on.")
        XCTAssertTrue(ReturnAssistantSkontoScreen.isVisible(raSkontoScreen.rowSavedAmount(Fixture.savedAmount)),
                      "Row should show -\(Fixture.savedAmount) EUR. Visible: \(raSkontoScreen.visibleTexts())")
        XCTAssertTrue(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be enabled while Skonto is on.")
        XCTAssertTrue(raSkontoScreen.footerPercentageBadge(percent: Fixture.percent).exists,
                      "Footer should show the \(Fixture.percent)% Skonto badge.")
        XCTAssertTrue(raSkontoScreen.footerSavings(amount: Fixture.savedAmount).exists,
                      "Footer should show the saved amount. Visible: \(raSkontoScreen.visibleTexts())")
        XCTAssertTrue(raSkontoScreen.footerTotal(amount: Fixture.amountAfterSkonto).exists,
                      "Footer total should be the amount after Skonto. Visible: \(raSkontoScreen.visibleTexts())")
    }

    /**
     PP-2808 — after switching Skonto off: amount hidden, normal info text, Edit disabled,
     footer Skonto texts gone and the total back to the full amount.
     */
    func testPP2808SkontoRowAfterSwitchingOff() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        raSkontoScreen.skontoSwitch.tap()

        XCTAssertFalse(raSkontoScreen.isSkontoSwitchOn, "Skonto switch should be off after tapping it.")
        let infoText = raSkontoScreen.rowText(matching: raSkontoScreen.normalMessagePattern(percent: Fixture.percent,
                                                                                            days: nil))
        XCTAssertTrue(infoText.waitForExistence(timeout: 5),
                      "Row should show the normal Skonto info text. Visible: \(raSkontoScreen.visibleTexts())")
        XCTAssertFalse(ReturnAssistantSkontoScreen.isVisible(raSkontoScreen.rowSavedAmount(Fixture.savedAmount)),
                       "Saved amount should be hidden while Skonto is off.")
        XCTAssertFalse(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be disabled while Skonto is off.")
        XCTAssertTrue(raSkontoScreen.anyFooterPercentageBadge.waitForNonExistence(timeout: 5),
                      "Footer Skonto badge should disappear.")
        XCTAssertFalse(raSkontoScreen.anyFooterSavings.exists, "Footer savings text should disappear.")
        XCTAssertTrue(raSkontoScreen.footerTotal(amount: Fixture.amountToPay).exists,
                      "Footer total should be the full amount. Visible: \(raSkontoScreen.visibleTexts())")
    }

    /**
     PP-2809 — Edit in the Skonto row opens the Skonto screen with the RA back button,
     Help, the invoice preview row, the active discount section, the info text and the
     final amount.
     */
    func testPP2809SkontoScreenOpenedFromReturnAssistant() {
        openReturnAssistantScreen(returnAssistant: true, skonto: true)

        raSkontoScreen.skontoEditButton.tap()

        XCTAssertTrue(raSkontoScreen.navigationBar.waitForExistence(timeout: 10),
                      "Skonto screen should open. Visible: \(raSkontoScreen.visibleTexts())")
        XCTAssertTrue(raSkontoScreen.backButton.exists, "Back button to the Digital invoice screen expected.")
        XCTAssertTrue(raSkontoScreen.helpButton.exists, "Help button expected.")
        XCTAssertTrue(raSkontoScreen.invoicePreviewTitle.exists, "Invoice preview title expected.")
        XCTAssertTrue(raSkontoScreen.invoicePreviewSubtitle.exists, "Invoice preview 'tap to view' expected.")
        XCTAssertTrue(raSkontoScreen.withDiscountTitle.exists, "'With Skonto discount' section expected.")
        XCTAssertTrue(raSkontoScreen.activeStatus.exists, "Discount should be marked active.")
        let banner = raSkontoScreen.infoBanner(matching: raSkontoScreen.normalMessagePattern(percent: Fixture.percent,
                                                                                             days: nil))
        XCTAssertTrue(banner.exists, "Normal Skonto info text with \(Fixture.percent)% expected.")
        XCTAssertTrue(raSkontoScreen.finalAmountField(amount: Fixture.amountAfterSkonto).exists,
                      "Final amount should be \(Fixture.amountAfterSkonto).")

        raSkontoScreen.backButton.tap()
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 5),
                      "Back should return to the Digital invoice screen.")
    }

    /**
     PP-2814 — Skonto off in the configuration: the RA screen has no Skonto row and no
     footer Skonto texts, in portrait and landscape.
     */
    func testPP2814SkontoOffHidesSkontoOnReturnAssistantScreen() {
        openReturnAssistantScreen(returnAssistant: true, skonto: false, expectSkontoRow: false)

        assertNoSkontoOnReturnAssistantScreen(orientation: "portrait")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 5),
                      "Digital invoice screen should stay after rotating.")
        assertNoSkontoOnReturnAssistantScreen(orientation: "landscape")
    }

    /**
     PP-2815 — RA and Skonto off in the configuration: the flow ends on the extraction
     (transaction summary) screen, never on the RA or Skonto screen, in portrait and
     landscape. The payment due / schedule hints are off too: with RA and Skonto off the
     fixture's due date would show their bottom sheet, which blocks the flow.
     */
    func testPP2815SkontoAndReturnAssistantOffOpensExtractionScreen() {
        configureFeatures(returnAssistant: false, skonto: false, paymentHints: false)
        importFixture()
        waitForAnalysisIfNeeded()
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
     Starts Photopayment and imports the Skonto + RA fixture through the Files picker.
     */
    private func importFixture() {
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        captureScreen.filesButton.tap()
        captureScreen.uploadFilesButton.tap()
        mainScreen.tapFileFromBestAvailableSource(fileName: TestFixtures.Files.raSkontoValid2028)
        if captureScreen.openGalleryButton.waitForExistence(timeout: 3) {
            captureScreen.openGalleryButton.tap()
        }
    }

    /**
     Imports the fixture, dismisses the RA onboarding and waits for the Digital invoice
     screen. Fails with the likely cause when the screen or the Skonto row is missing.
     */
    private func openReturnAssistantScreen(returnAssistant: Bool,
                                           skonto: Bool,
                                           expectSkontoRow: Bool = true) {
        configureFeatures(returnAssistant: returnAssistant, skonto: skonto)
        importFixture()

        guard returnAssistantScreen.getStartedButton.waitForExistence(timeout: 60) else {
            let cause = raSkontoScreen.navigationBar.exists
                ? "The Skonto screen opened instead — the API returned no line items."
                : "The Return Assistant onboarding never appeared."
            XCTFail("\(cause) Visible: \(raSkontoScreen.visibleTexts())")
            return
        }
        returnAssistantScreen.getStartedButton.tap()
        XCTAssertTrue(returnAssistantScreen.digitalInvoiceTitleText.waitForExistence(timeout: 10),
                      "Digital invoice screen expected. Visible: \(raSkontoScreen.visibleTexts())")
        if expectSkontoRow {
            XCTAssertTrue(raSkontoScreen.skontoRow.waitForExistence(timeout: 5),
                          "Digital invoice screen has no Skonto row — the API returned no skontoDiscounts. " +
                          "Visible: \(raSkontoScreen.visibleTexts())")
        }
    }

    // MARK: - Assertions

    private func assertNoSkontoOnReturnAssistantScreen(orientation: String) {
        XCTAssertFalse(raSkontoScreen.skontoRow.exists,
                       "No Skonto row expected in \(orientation). Visible: \(raSkontoScreen.visibleTexts())")
        XCTAssertFalse(raSkontoScreen.anyFooterPercentageBadge.exists,
                       "No footer Skonto badge expected in \(orientation).")
        XCTAssertFalse(raSkontoScreen.anyFooterSavings.exists,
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
        XCTAssertFalse(raSkontoScreen.navigationBar.exists,
                       "Skonto screen must not appear in \(orientation).")
    }
}
