//
//  FraudWarningContent.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Content shape for `FraudWarningView` — one case per visual variant.
 Produced by `FraudWarningIBANResolver.resolve(...)` and carried through
 `FraudWarningCoordinator` → `FraudWarningViewModel` to the view.

 Each case carries only the raw values the view needs: no `GiniColorScheme`,
 no SwiftUI types, no closures. The view resolves display strings via
 `NSLocalizedStringPreferredGiniBankFormat` and the per-row country hint
 via `hintCountryCode(for:senderCountry:)`.
 */
enum FraudWarningContent: Equatable {

    /**
     QR code IBAN differs from one or more printed IBANs. No sender
     information is shown. The picker sheet presents the QR IBAN plus
     every surviving printed IBAN for the user to pick. `printedIBANs`
     is always non-empty — the resolver suppresses the warning when
     nothing survives the dedupe/QR-exclusion filter.
     */
    case qrPrinted(qrIBAN: String, printedIBANs: [String])

    /**
     Sender's country differs from the IBAN's country. Sender + the single
     IBAN row are rendered as a two-row list with a hairline between; the
     IBAN row shows an inline red country hint. The picker sheet is not
     shown — Proceed hands off directly with no IBAN choice.
     */
    case country(senderName: String?,
                 senderCountry: String,
                 iban: String)

    /**
     Both signals present. A SenderCard sits above the IBAN rows; the
     per-row red country hint shows only on rows whose IBAN country prefix
     differs from `senderCountry`. The picker sheet presents the QR IBAN
     plus every surviving printed IBAN for the user to pick.
     `printedIBANs` is always non-empty.
     */
    case combined(senderName: String?,
                  senderCountry: String,
                  qrIBAN: String,
                  printedIBANs: [String])

    /**
     `true` when the "Proceed anyway" tap should open the IBAN selection
     sheet. `false` for the country-only variant — a single IBAN leaves
     nothing to pick.
     */
    var shouldPresentIBANPicker: Bool {
        switch self {
        case .qrPrinted, .combined: return true
        case .country: return false
        }
    }

    /**
     QR IBAN plus the ordered printed-IBAN list for the picker when
     `shouldPresentIBANPicker` is `true`, else `nil`. Used by
     `FraudWarningContainer` to build the `IBANSelectionSheetViewModel`.
     `printedIBANs` is non-empty — a `.qrPrinted` or `.combined` with no
     surviving printed IBAN can never be produced.
     */
    var pickerIBANs: (qrIBAN: String, printedIBANs: [String])? {
        /// Split arms per variant — a combined `.qrPrinted, .combined` pattern
        /// collapses the two destructures into one Sonar branch, which hides
        /// coverage even when both arms have tests. One case per line matches
        /// `shouldPresentIBANPicker` above.
        switch self {
        case let .qrPrinted(qrIBAN, printedIBANs):
            return (qrIBAN, printedIBANs)
        case let .combined(_, _, qrIBAN, printedIBANs):
            return (qrIBAN, printedIBANs)
        case .country:
            return nil
        }
    }

    /**
     Sender country propagated into the IBAN selection sheet so the sheet
     can render the same per-row red country-mismatch hint that the
     preceding fraud warning screen shows. `nil` for `.qrPrinted` (no
     sender signal) and `.country` (no picker is presented).
     */
    var pickerSenderCountry: String? {
        switch self {
        case let .combined(_, senderCountry, _, _): return senderCountry
        case .qrPrinted, .country: return nil
        }
    }

    /**
     ISO 3166-1 alpha-2 country prefix of `iban` when it differs from
     `senderCountry`, otherwise `nil`. Returns `nil` for IBANs whose first
     two characters are not two letters (defensive — malformed input).
     */
    static func hintCountryCode(for iban: String,
                                senderCountry: String) -> String? {
        let normalized = iban.filter { !$0.isWhitespace }.uppercased()
        guard normalized.count >= 2 else { return nil }
        let prefix = String(normalized.prefix(2))
        guard prefix.allSatisfy({ $0.isLetter }) else { return nil }
        guard prefix != senderCountry.uppercased() else { return nil }
        return prefix
    }

    /**
     Localized country-mismatch hint for `iban`, or `nil` when its country
     matches `senderCountry`.
     */
    static func countryHint(for iban: String,
                            senderCountry: String,
                            locale: Locale = .current) -> String? {
        guard let code = hintCountryCode(for: iban,
                                         senderCountry: senderCountry) else {
            return nil
        }
        let name = FraudCountryName.displayCountry(code: code, in: locale)
        let format = NSLocalizedStringPreferredGiniBankFormat("ginibank.fraud.warning.row.country.hint",
                                                              comment: "")
        return String(format: format, name)
    }
}

/**
 Resolves an ISO 3166-1 alpha-2 country code to a localized country name
 in `locale`, falling back to the raw uppercase code when the system does
 not know the region. Matches the Android `countryDisplayName(code, locale)`
 helper so both platforms share the same fallback behaviour.
 */
enum FraudCountryName {

    /**
     Localized country name for `code` in `locale`, or the raw uppercase
     code when the system returns nothing, a blank value, or echoes the
     code itself.
     */
    static func displayCountry(code: String,
                               in locale: Locale) -> String {
        let normalized = code.uppercased()
        guard let name = locale.localizedString(forRegionCode: normalized)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty,
              name.caseInsensitiveCompare(normalized) != .orderedSame else {
            return normalized
        }
        return name
    }
}
