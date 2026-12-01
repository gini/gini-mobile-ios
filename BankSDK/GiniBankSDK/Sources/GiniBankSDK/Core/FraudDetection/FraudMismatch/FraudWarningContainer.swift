//
//  FraudWarningContainer.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit
import GiniUtilites

/**
 Composition root for the fraud warning screen. Observes
 `FraudWarningViewModel` and drives the IBAN selection sheet when the user
 taps Proceed. Hosted by `FraudWarningCoordinator.start()`.
 */
struct FraudWarningContainer: View {

    @ObservedObject var viewModel: FraudWarningViewModel

    @State private var isShowingPicker: Bool = false
    @State private var pickerSelection: IBANChoice?

    var body: some View {
        FraudWarningView(viewModel: viewModel,
                         onCancel: viewModel.didTapCancel,
                         onProceed: handleProceedTap)
            .giniBottomSheet(isPresented: $isShowingPicker,
                             onDismiss: resetPickerSelection) {
                pickerSheet
            }
    }

    @ViewBuilder
    private var pickerSheet: some View {
        if let pickerViewModel = Self.makePickerViewModel(for: viewModel.content,
                                                          hintResolver: Self.countryHint(for:senderCountry:)) {
            IBANSelectionSheet(viewModel: pickerViewModel,
                               selection: $pickerSelection,
                               onContinue: handleContinue)
        }
    }

    /**
     On Proceed: open the IBAN selection sheet when the current content has
     an IBAN pair to pick from (`.qrPrinted` or `.combined`); otherwise fire
     Proceed directly with no selection (`.country` has a single IBAN, so
     there is nothing to choose).
     */
    private func handleProceedTap() {
        if viewModel.content.shouldPresentIBANPicker {
            isShowingPicker = true
        } else {
            viewModel.didTapProceed()
        }
    }

    private func resetPickerSelection() {
        pickerSelection = nil
    }

    private func handleContinue(_ choice: IBANChoice) {
        isShowingPicker = false
        pickerSelection = nil
        viewModel.didConfirmIBAN(choice)
    }

    /**
     Builds the `IBANSelectionSheetViewModel` for the given fraud content
     variant. Returns `nil` for `.country`, which has a single IBAN and no
     picker. The `hintResolver` closure carries the per-IBAN country-mismatch
     string ("From Czechia, not the sender's country") into the sheet so
     the composition root stays in charge of localization, matching the
     "sheet performs no localization" doc on `IBANSelectionSheetViewModel`.

     `internal static` so `FraudWarningContainerPickerTests` can assert the
     resolved VM per content variant without hosting the view.
     */
    static func makePickerViewModel(for content: FraudWarningContent,
                                    hintResolver: (_ iban: String, _ senderCountry: String) -> String?) -> IBANSelectionSheetViewModel? {
        guard let ibans = content.pickerIBANs else { return nil }
        let senderCountry = content.pickerSenderCountry
        let qrFooter = senderCountry.flatMap { hintResolver(ibans.qrIBAN, $0) }
        let printedFooter = senderCountry.flatMap { hintResolver(ibans.printedIBAN, $0) }
        return IBANSelectionSheetViewModel(title: localized("ginibank.fraud.iban.selection.title"),
                                           qrRowTitle: localized("ginibank.fraud.iban.selection.row.qr.label"),
                                           printedRowTitle: localized("ginibank.fraud.iban.selection.row.printed.label"),
                                           footerHint: localized("ginibank.fraud.iban.selection.footer.hint"),
                                           continueCTA: localized("ginibank.fraud.iban.selection.cta.continue"),
                                           validationErrorMessage: localized("ginibank.fraud.iban.selection.validation.select.iban"),
                                           continueHintWhenNoSelection: localized("ginibank.fraud.iban.selection.validation.select.iban"),
                                           qrIBAN: ibans.qrIBAN,
                                           printedIBANs: [ibans.printedIBAN],
                                           giniColorScheme: UIColor.giniBankColorScheme(),
                                           qrIBANFooter: qrFooter,
                                           printedIBANFooters: [printedFooter],
                                           rowFonts: rowFonts,
                                           sheetFonts: sheetFonts)
    }

    /**
     Static mirror of `FraudWarningViewModel.countryHint(for:senderCountry:)`
     so `makePickerViewModel` can resolve per-IBAN hint strings without
     holding a `FraudWarningViewModel` instance.
     */
    static func countryHint(for iban: String,
                            senderCountry: String) -> String? {
        guard let code = FraudWarningContent.hintCountryCode(for: iban,
                                                             senderCountry: senderCountry) else {
            return nil
        }
        let name = FraudCountryName.displayCountry(code: code, in: .current)
        return String(format: localized("ginibank.fraud.warning.row.country.hint"), name)
    }

    /** Looks up a localized string in the Bank SDK bundle with host-app override support. */
    private static func localized(_ key: String) -> String {
        NSLocalizedStringPreferredGiniBankFormat(key, comment: "")
    }

    private static var rowFonts: GiniOptionRow.FontConfiguration {
        GiniOptionRow.FontConfiguration(title: font(.caption1),
                                        content: font(.body),
                                        footer: font(.caption2))
    }

    private static var sheetFonts: IBANSelectionSheetViewModel.FontConfig {
        IBANSelectionSheetViewModel.FontConfig(title: font(.title3),
                                               validationError: font(.footnote),
                                               footerHint: font(.footnote),
                                               continueCTA: font(.body))
    }

    /** Resolves a Bank configuration font with a system fallback for the given text style. */
    private static func font(_ style: UIFont.TextStyle) -> UIFont {
        GiniBankConfiguration.shared.textStyleFonts[style] ?? UIFont.preferredFont(forTextStyle: style)
    }
}
