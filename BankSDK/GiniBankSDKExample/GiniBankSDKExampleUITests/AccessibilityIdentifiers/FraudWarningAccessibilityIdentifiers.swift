//
//  FraudWarningAccessibilityIdentifiers.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Test-side mirror of the SDK enum `FraudWarningAccessibilityIdentifier`
 (`BankSDK/GiniBankSDK/.../FraudWarningAccessibilityIdentifier.swift`).

 Kept as a separate enum so the UI-test target does not need to `@testable
 import GiniBankSDK` just to reach the raw strings. If a string changes on
 either side, grep for the raw value to resync.
 */
enum FraudWarningAccessibilityIdentifiers: String {

    case title = "fraudWarning.title"
    case body = "fraudWarning.body"
    case cancelButton = "fraudWarning.cancelButton"
    case proceedButton = "fraudWarning.proceedButton"
    case protectMyselfExpandable = "fraudWarning.protectMyselfExpandable"

    case ibanSelectionTitle = "fraudWarning.ibanSelection.title"
    case ibanSelectionRowQR = "fraudWarning.ibanSelection.row.qr"
    case ibanSelectionRowPrinted = "fraudWarning.ibanSelection.row.printed"
    case ibanSelectionContinueButton = "fraudWarning.ibanSelection.continueButton"
    case ibanSelectionValidation = "fraudWarning.ibanSelection.validation"

    /** Identifier for the printed-IBAN row at `index` in the sheet. */
    static func ibanSelectionRowPrinted(at index: Int) -> String {
        "\(FraudWarningAccessibilityIdentifiers.ibanSelectionRowPrinted.rawValue).\(index)"
    }
}
