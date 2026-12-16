//
//  IBANSelectionSheetViewModel.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import GiniUtilites
import UIKit

/**
 Immutable configuration for `IBANSelectionSheet`. Carries pre-localized
 strings, the IBAN values to pick from, the host SDK's `GiniColorScheme`,
 and font bundles. The sheet performs no `NSLocalizedString` lookup, no
 `UIColor` resolution, and no `UIFont` math of its own.
 */
struct IBANSelectionSheetViewModel {

    /**
     Fonts used by the sheet's non-row text. Each is optional; `nil` falls
     back to a SwiftUI system font that respects Dynamic Type. Non-`nil`
     values bridge to SwiftUI via `Font(giniFont:)`.

     The Continue CTA is NOT carried here — it routes through
     `GiniButtonStyle(GiniBankConfiguration.shared.primaryButtonConfiguration)`,
     so its font (and every other visual attribute) comes from the
     configuration's `titleFont` override point.
     */
    struct FontConfig {
        let title: UIFont?
        let validationError: UIFont?
        let footerHint: UIFont?

        init(title: UIFont? = nil,
             validationError: UIFont? = nil,
             footerHint: UIFont? = nil) {
            self.title = title
            self.validationError = validationError
            self.footerHint = footerHint
        }
    }

    let title: String
    let qrRowTitle: String
    let printedRowTitle: String
    let footerHint: String
    let continueCTA: String
    let validationErrorMessage: String

    /**
     VoiceOver hint read after the "Continue" button label when no row is
     selected. Held separately from `validationErrorMessage` so callers can
     localize the two strings independently.
     */
    let continueHintWhenNoSelection: String

    let qrIBAN: String

    /**
     Printed IBAN candidates in document order. Caller is responsible for
     dedupe (case-insensitive, whitespace-insensitive) against `qrIBAN` and
     across itself. Non-empty.
     */
    let printedIBANs: [String]

    /**
     Red warning line shown under the QR-IBAN row (e.g. "From Czechia, not
     the sender's country"). `nil` when no warning applies — e.g. the
     `.qrPrinted` fraud variant has no sender country to compare against.
     */
    let qrIBANFooter: String?

    /**
     Red warning lines shown under each printed IBAN row, parallel to
     `printedIBANs`. `nil` entries render the row with no footer. The array
     is zero-padded by the sheet when shorter than `printedIBANs`, so
     callers only need to supply entries for rows that actually warrant a
     warning.
     */
    let printedIBANFooters: [String?]

    let giniColorScheme: GiniColorScheme
    let rowFonts: GiniOptionRow.FontConfiguration
    let sheetFonts: FontConfig

    init(title: String,
         qrRowTitle: String,
         printedRowTitle: String,
         footerHint: String,
         continueCTA: String,
         validationErrorMessage: String,
         continueHintWhenNoSelection: String,
         qrIBAN: String,
         printedIBANs: [String],
         giniColorScheme: GiniColorScheme,
         qrIBANFooter: String? = nil,
         printedIBANFooters: [String?] = [],
         rowFonts: GiniOptionRow.FontConfiguration = .init(),
         sheetFonts: FontConfig = .init()) {
        self.title = title
        self.qrRowTitle = qrRowTitle
        self.printedRowTitle = printedRowTitle
        self.footerHint = footerHint
        self.continueCTA = continueCTA
        self.validationErrorMessage = validationErrorMessage
        self.continueHintWhenNoSelection = continueHintWhenNoSelection
        self.qrIBAN = qrIBAN
        self.printedIBANs = printedIBANs
        self.qrIBANFooter = qrIBANFooter
        self.printedIBANFooters = printedIBANFooters
        self.giniColorScheme = giniColorScheme
        self.rowFonts = rowFonts
        self.sheetFonts = sheetFonts
    }

    /** Footer for the printed IBAN at `index`, or `nil` when `printedIBANFooters` has no entry at that index. */
    func printedIBANFooter(at index: Int) -> String? {
        guard printedIBANFooters.indices.contains(index) else { return nil }
        return printedIBANFooters[index]
    }
}
