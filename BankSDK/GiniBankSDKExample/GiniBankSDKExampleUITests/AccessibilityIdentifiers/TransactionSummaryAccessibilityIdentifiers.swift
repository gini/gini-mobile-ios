//
//  TransactionSummaryAccessibilityIdentifiers.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Accessibility identifiers for the demo app's Transfer Summary / Transaction Summary screen.
 Compiled into both the host app and the UI test target so the identifier string
 lives in one place.
 */
enum TransactionSummaryAccessibilityIdentifiers: String {

    /** Navigation bar "Done" button that submits the transfer and closes the SDK. */
    case doneButton = "transactionSummary.doneButton"
}
