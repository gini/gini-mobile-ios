//
//  GiniSkontoReturnAssistantMockBackendUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Xray "QAlity imported test cases / Skonto + RA" — the date edge cases: cash only, expires
 today, expired, and cash only expiring today.

 They need a Skonto due date of today or yesterday on every run. No committed document can
 hold that, and the real API drops an expired Skonto, so these tests run against
 `UITestMockBackend` with the `skontoReturnAssistant*` scenarios: two line items
 (30.00 + 12.00 EUR) and a 3 % Skonto. Any PDF works as the uploaded document.

 The tests assert what iOS does today. Where that differs from Xray (cash only, expired, and
 cash only expiring today: the switch starts off and Edit is disabled), each test says so.
 */
class GiniSkontoReturnAssistantMockBackendUITests: GiniBankSDKExampleUITests {

    /**
     Mirrors `UITestMockSkontoData` in the example app.
     */
    private enum MockData {
        static let percent = 3
        static let cashOnlyRemainingDays = 14
    }

    private var raSkontoScreen: ReturnAssistantSkontoScreen!

    override func setUpWithError() throws {
        try super.setUpWithError()
        raSkontoScreen = ReturnAssistantSkontoScreen(app: app, locale: Locale.current.languageCode ?? "en")
    }

    // MARK: - Tests

    /**
     Cash-only Skonto, still valid: switch starts off, cash info text with the
     remaining days, Edit disabled. Xray expects switch and Edit enabled.
     */
    func testCashOnlySkontoStillValid() {
        openReturnAssistantScreen(scenario: "skontoReturnAssistantCashOnly")

        XCTAssertFalse(raSkontoScreen.isSkontoSwitchOn, "iOS starts a cash-only Skonto switched off.")
        assertRowText(raSkontoScreen.cashMessagePattern(percent: MockData.percent,
                                                        days: MockData.cashOnlyRemainingDays))
        XCTAssertFalse(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be disabled while Skonto is off.")
    }

    /**
     Skonto expires today: switch on, "Pay today" info text, Edit enabled.
     */
    func testSkontoExpiresToday() {
        openReturnAssistantScreen(scenario: "skontoReturnAssistantExpiresToday")

        XCTAssertTrue(raSkontoScreen.isSkontoSwitchOn, "Skonto switch should be on.")
        assertRowText(raSkontoScreen.todayMessagePattern(percent: MockData.percent))
        XCTAssertTrue(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be enabled while Skonto is on.")
    }

    /**
     Expired Skonto: switch off, "expired" info text, Edit disabled. Xray expects
     a disabled switch; on iOS it stays tappable and turns the Skonto on.
     */
    func testExpiredSkonto() {
        openReturnAssistantScreen(scenario: "skontoReturnAssistantExpired")

        XCTAssertFalse(raSkontoScreen.isSkontoSwitchOn, "Expired Skonto should start switched off.")
        assertRowText(raSkontoScreen.expiredMessagePattern(percent: MockData.percent))
        XCTAssertFalse(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be disabled for an expired Skonto.")
        XCTAssertTrue(raSkontoScreen.skontoSwitch.isEnabled,
                      "iOS keeps the switch of an expired Skonto enabled (Xray expects it disabled).")
    }

    /**
     Cash-only Skonto that expires today: switch off, "pay in cash today" info text,
     Edit disabled. The text matches Xray (Android shows the normal text instead); the switch
     and Edit states do not.
     */
    func testCashOnlySkontoExpiringToday() {
        openReturnAssistantScreen(scenario: "skontoReturnAssistantCashToday")

        XCTAssertFalse(raSkontoScreen.isSkontoSwitchOn, "iOS starts a cash-only Skonto switched off.")
        assertRowText(raSkontoScreen.cashTodayMessagePattern(percent: MockData.percent))
        XCTAssertFalse(raSkontoScreen.skontoEditButton.isEnabled, "Edit should be disabled while Skonto is off.")
    }

    // MARK: - Journey

    /**
     Relaunches with the mock scenario (RA and Skonto flags on), uploads a PDF, dismisses the
     RA onboarding and waits for the Skonto row.
     */
    private func openReturnAssistantScreen(scenario: String) {
        extraLaunchArguments = ["-UITestMockScenario", scenario,
                                "-UITestMockClientConfig", "skontoEnabled=true,returnAssistantEnabled=true"]
        relaunch()
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.testImage)

        guard returnAssistantScreen.getStartedButton.waitForExistence(timeout: 30) else {
            XCTFail("Return Assistant onboarding never appeared for scenario \(scenario). " +
                    "Visible: \(raSkontoScreen.visibleTexts())")
            return
        }
        returnAssistantScreen.getStartedButton.tap()
        XCTAssertTrue(raSkontoScreen.skontoRow.waitForExistence(timeout: 10),
                      "Digital invoice screen has no Skonto row for scenario \(scenario). " +
                      "Visible: \(raSkontoScreen.visibleTexts())")
    }

    private func assertRowText(_ pattern: String,
                               file: StaticString = #filePath,
                               line: UInt = #line) {
        XCTAssertTrue(raSkontoScreen.rowText(matching: pattern).waitForExistence(timeout: 5),
                      "Skonto row should show text matching '\(pattern)'. Visible: \(raSkontoScreen.visibleTexts())",
                      file: file, line: line)
    }
}
