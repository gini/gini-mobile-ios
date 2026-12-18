//
//  FraudWarningAccessibilityIdentifier.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Stable accessibility identifiers for the fraud warning surface
 (`FraudWarningView` + `IBANSelectionSheet`).

 Identifier-first lookup lets UI tests reach the fraud sheet in any locale
 without the per-language text switches that other legacy page objects still
 carry. These identifiers are **test hooks only** — they never reach VoiceOver
 (VoiceOver reads `accessibilityLabel`, not `accessibilityIdentifier`), so
 adding or renaming them is safe for accessibility.
 */
enum FraudWarningAccessibilityIdentifier: String {

    /** Warning title ("IBAN doesn't match ...", "We found two problems ..."). */
    case title = "fraudWarning.title"

    /** Warning subtitle below the title. */
    case body = "fraudWarning.body"

    /** Cancel transfer button — the primary, filled button. */
    case cancelButton = "fraudWarning.cancelButton"

    /** Proceed anyway button — the secondary, outlined button. */
    case proceedButton = "fraudWarning.proceedButton"

    /** "How do I protect myself?" expandable section (`GiniExpandableInfoView`). */
    case protectMyselfExpandable = "fraudWarning.protectMyselfExpandable"

    /** Title of the IBAN selection bottom sheet. */
    case ibanSelectionTitle = "fraudWarning.ibanSelection.title"

    /** Row showing the QR-code IBAN in the selection sheet. */
    case ibanSelectionRowQR = "fraudWarning.ibanSelection.row.qr"

    /** Row showing the printed IBAN in the selection sheet. */
    case ibanSelectionRowPrinted = "fraudWarning.ibanSelection.row.printed"

    /** Continue button in the IBAN selection sheet. */
    case ibanSelectionContinueButton = "fraudWarning.ibanSelection.continueButton"

    /** Inline validation line shown when Continue is tapped with no selection. */
    case ibanSelectionValidation = "fraudWarning.ibanSelection.validation"
}
