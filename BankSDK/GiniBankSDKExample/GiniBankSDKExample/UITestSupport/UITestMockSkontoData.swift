//
//  UITestMockSkontoData.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

// Test scaffolding must never ship in the production binary; UI test runs
// (locally and on BrowserStack) always build the Debug configuration.
#if DEBUG

/**
 Amounts served by the `skontoReturnAssistant*` mock scenarios of `UITestMockBackend`.
 The UI tests assert against the same numbers (`UITestSkontoReturnAssistantFixture.Mock`
 in the UI test target) — keep both in sync.
 */
enum UITestMockSkontoData {

    /**
     Gross price of the first line item, `"30.00:EUR"`.
     */
    static let lineItem1Price = "30.00:EUR"

    /**
     Gross price of the second line item, `"12.00:EUR"`.
     */
    static let lineItem2Price = "12.00:EUR"

    /**
     Invoice total (`amountToPay`), the sum of both line items.
     */
    static let amountToPay = "42.00:EUR"

    /**
     Skonto percentage.
     */
    static let percentage = "3"

    /**
     Amount to pay with Skonto: 42.00 − 3 %.
     */
    static let skontoAmountToPay = "40.74:EUR"

    /**
     Amount saved with Skonto.
     */
    static let skontoAmountDiscounted = "1.26:EUR"

    /**
     Remaining days of the cash-only (not today) scenario.
     */
    static let cashOnlyRemainingDays = 14
}

#endif
