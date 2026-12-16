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

    private typealias MockData = TestFixtures.SkontoReturnAssistantMock
    private typealias Scenario = TestFixtures.SkontoReturnAssistantScenario

    // MARK: - Tests

    /**
     Cash-only Skonto, still valid: switch starts off, cash info text with the
     remaining days, Edit disabled. Xray expects switch and Edit enabled.
     */
    func testCashOnlySkontoStillValid() {
        openReturnAssistantScreen(scenario: Scenario.cashOnly)

        XCTAssertFalse(returnAssistantScreen.isSkontoRowSwitchOn, "iOS starts a cash-only Skonto switched off.")
        assertRowText(skontoScreen.infoMessagePattern(.cash,
                                                      percent: MockData.percent,
                                                      days: MockData.cashOnlyRemainingDays))
        XCTAssertFalse(returnAssistantScreen.skontoRowEditButton.isEnabled,
                       "Edit should be disabled while Skonto is off.")
    }

    /**
     Skonto expires today: switch on, "Pay today" info text, Edit enabled.
     */
    func testSkontoExpiresToday() {
        openReturnAssistantScreen(scenario: Scenario.expiresToday)

        XCTAssertTrue(returnAssistantScreen.isSkontoRowSwitchOn, "Skonto switch should be on.")
        assertRowText(skontoScreen.infoMessagePattern(.today, percent: MockData.percent))
        XCTAssertTrue(returnAssistantScreen.skontoRowEditButton.isEnabled,
                      "Edit should be enabled while Skonto is on.")
    }

    /**
     Expired Skonto: switch off, "expired" info text, Edit disabled. Xray expects
     a disabled switch; on iOS it stays tappable and turns the Skonto on.
     */
    func testExpiredSkonto() {
        openReturnAssistantScreen(scenario: Scenario.expired)

        XCTAssertFalse(returnAssistantScreen.isSkontoRowSwitchOn, "Expired Skonto should start switched off.")
        assertRowText(skontoScreen.infoMessagePattern(.expired, percent: MockData.percent))
        XCTAssertFalse(returnAssistantScreen.skontoRowEditButton.isEnabled,
                       "Edit should be disabled for an expired Skonto.")
        XCTAssertTrue(returnAssistantScreen.skontoRowSwitch.isEnabled,
                      "iOS keeps the switch of an expired Skonto enabled (Xray expects it disabled).")
    }

    /**
     Cash-only Skonto that expires today: switch off, "pay in cash today" info text,
     Edit disabled. The text matches Xray (Android shows the normal text instead); the switch
     and Edit states do not.
     */
    func testCashOnlySkontoExpiringToday() {
        openReturnAssistantScreen(scenario: Scenario.cashToday)

        XCTAssertFalse(returnAssistantScreen.isSkontoRowSwitchOn, "iOS starts a cash-only Skonto switched off.")
        assertRowText(skontoScreen.infoMessagePattern(.cashToday, percent: MockData.percent))
        XCTAssertFalse(returnAssistantScreen.skontoRowEditButton.isEnabled,
                       "Edit should be disabled while Skonto is off.")
    }

    // MARK: - Journey

    /**
     Relaunches with the mock scenario (RA and Skonto flags on), uploads a PDF, dismisses the
     RA onboarding and waits for the Skonto row.
     */
    private func openReturnAssistantScreen(scenario: String) {
        extraLaunchArguments = [TestFixtures.MockBackend.scenarioArgument, scenario,
                                TestFixtures.MockBackend.clientConfigArgument,
                                TestFixtures.MockBackend.skontoAndReturnAssistantEnabled]
        relaunch()
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.testImage)

        guard returnAssistantScreen.getStartedButton.waitForExistence(timeout: 30) else {
            XCTFail("Return Assistant onboarding never appeared for scenario \(scenario).")
            return
        }
        returnAssistantScreen.getStartedButton.tap()
        XCTAssertTrue(returnAssistantScreen.skontoRow.waitForExistence(timeout: 10),
                      "Digital invoice screen has no Skonto row for scenario \(scenario).")
    }

    private func assertRowText(_ pattern: String,
                               file: StaticString = #filePath,
                               line: UInt = #line) {
        XCTAssertTrue(returnAssistantScreen.skontoRowText(matching: pattern).waitForExistence(timeout: 5),
                      "Skonto row should show text matching '\(pattern)'.",
                      file: file, line: line)
    }
}
