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
        let scheme = UIColor.giniBankColorScheme()
        FraudWarningView(viewModel: viewModel,
                         onCancel: viewModel.didTapCancel,
                         onProceed: handleProceedTap)
            .giniBottomSheet(isPresented: $isShowingPicker,
                             backgroundColor: scheme.background.secondary,
                             grabberColor: scheme.placeholder.background,
                             onDismiss: resetPickerSelection,
                             grabberAccessibility: pickerGrabberAccessibility) {
                pickerSheet
            }
    }

    /**
     VoiceOver affordance for the IBAN picker sheet's grabber. Label
     and hint come from the shared Bank SDK strings; `onTap` collapses
     the sheet, mirroring what drag-to-dismiss does for sighted users.
     */
    private var pickerGrabberAccessibility: GrabberAccessibility {
        GrabberAccessibility(label: Self.localized("ginibank.fraud.sheet.grabber.label"),
                             hint: Self.localized("ginibank.fraud.sheet.grabber.hint"),
                             onTap: { isShowingPicker = false })
    }

    @ViewBuilder
    private var pickerSheet: some View {
        if let pickerViewModel = Self.makePickerViewModel(for: viewModel.content) {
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
     picker. Per-IBAN country-mismatch footers are resolved via
     `FraudWarningContent.countryHint(for:senderCountry:)` — the same
     helper the fraud warning screen uses — so both surfaces render the
     identical hint.

     `internal static` so `FraudWarningContainerPickerTests` can assert the
     resolved VM per content variant without hosting the view.
     */
    static func makePickerViewModel(for content: FraudWarningContent) -> IBANSelectionSheetViewModel? {
        guard let ibans = content.pickerIBANs else { return nil }
        let senderCountry = content.pickerSenderCountry
        let qrFooter = senderCountry.flatMap {
            FraudWarningContent.countryHint(for: ibans.qrIBAN, senderCountry: $0)
        }
        let printedFooters: [String?] = ibans.printedIBANs.map { iban in
            senderCountry.flatMap {
                FraudWarningContent.countryHint(for: iban, senderCountry: $0)
            }
        }
        return IBANSelectionSheetViewModel(title: localized("ginibank.fraud.iban.selection.title"),
                                           qrRowTitle: localized("ginibank.fraud.iban.selection.row.qr.label"),
                                           printedRowTitle: localized("ginibank.fraud.iban.selection.row.printed.label"),
                                           footerHint: localized("ginibank.fraud.iban.selection.footer.hint"),
                                           continueCTA: localized("ginibank.fraud.iban.selection.cta.continue"),
                                           validationErrorMessage: localized("ginibank.fraud.iban.selection.validation.select.iban"),
                                           continueHintWhenNoSelection: localized("ginibank.fraud.iban.selection.validation.select.iban"),
                                           qrIBAN: ibans.qrIBAN,
                                           printedIBANs: ibans.printedIBANs,
                                           giniColorScheme: UIColor.giniBankColorScheme(),
                                           qrIBANFooter: qrFooter,
                                           printedIBANFooters: printedFooters,
                                           rowFonts: FraudWarningFonts.rowConfiguration,
                                           sheetFonts: FraudWarningFonts.sheetConfiguration)
    }

    private static func localized(_ key: String) -> String {
        NSLocalizedStringPreferredGiniBankFormat(key, comment: "")
    }
}
