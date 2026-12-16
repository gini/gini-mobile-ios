//
//  UITestSkontoReturnAssistantFixture.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Values of the Skonto + Return Assistant UI tests: the mock backend scenarios, the values
 they serve, and what the real API extracts from `TestFixtures.Files.raSkontoValid2028`.
 */
enum UITestSkontoReturnAssistantFixture {

    /**
     `UITestMockScenario` names of the date edge cases.
     */
    enum Scenario {
        static let cashOnly = "skontoReturnAssistantCashOnly"
        static let expiresToday = "skontoReturnAssistantExpiresToday"
        static let expired = "skontoReturnAssistantExpired"
        static let cashToday = "skontoReturnAssistantCashToday"
    }

    /**
     Test-side mirror of the app-target `UITestMockSkontoData`
     (`UITestMockSkontoData.swift`). Values must stay identical — the UI-test target can't
     import the example app's internal types.
     */
    enum Mock {
        static let percent = 3
        static let cashOnlyRemainingDays = 14
    }

    /**
     What the real API extracts from `TestFixtures.Files.raSkontoValid2028`.
     */
    enum RealInvoice {
        static let percent = 3
        static let amountToPay = "105.20"
        static let amountAfterSkonto = "102.04"
        static let savedAmount = "3.16"
    }

    /**
     An amount as the Bank SDK displays it: the device's number format with two decimals,
     followed by "EUR" (`Price.localizedStringWithCurrencyCode`), e.g. `"1.26"` → `"1,26 EUR"`
     on a German-region device and `"1.26 EUR"` on a US one. The UI test runs on the same
     device as the app, so `Locale.current` matches.
     - Parameter amount: The amount with a `.` decimal separator, e.g. `"102.04"`.
     */
    static func displayedEUR(_ amount: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let value = NSDecimalNumber(string: amount, locale: Locale(identifier: "en_US_POSIX"))
        return "\(formatter.string(from: value) ?? amount) EUR"
    }
}
