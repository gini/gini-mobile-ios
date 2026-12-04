//
//  IBANSelectionSheetViewModelTests.swift
//  GiniBankSDKTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import Testing
import UIKit
@testable import GiniBankSDK
@testable import GiniUtilites

// Suites and tests cannot be marked `@available(iOS 16.0, *)` because Swift
// Testing's macros refuse to decorate availability-marked declarations. Each
// body uses `guard #available(iOS 16.0, *) else { return }`; on CI (iOS 26.2)
// the guard always passes.

/**
 Round-trip tests for `IBANSelectionSheetViewModel` — an immutable
 configuration carrier, so the surface worth testing is "every piece the
 sheet reads is stored by `init` verbatim." Behavior of the view itself
 is verified via previews + manual QA.
 */
@Suite("IBANSelectionSheetViewModel")
struct IBANSelectionSheetViewModelTests {

    private static func makeColorScheme() -> GiniColorScheme {
        UIColor.giniBankColorScheme()
    }

    private static func sentinelFont(size: CGFloat) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: .medium)
    }

    @Test("init stores every display string verbatim so the sheet reads pre-localized copy")
    func initStoresAllDisplayStrings() {
        guard #available(iOS 16.0, *) else { return }
        let viewModel = IBANSelectionSheetViewModel(title: "To continue, select one of the IBANs",
                                                    qrRowTitle: "In the QR code",
                                                    printedRowTitle: "Printed on the document",
                                                    footerHint: "You can still check the IBAN on the next screen.",
                                                    continueCTA: "Continue",
                                                    validationErrorMessage: "Select an IBAN to continue",
                                                    continueHintWhenNoSelection: "Select an IBAN to continue, then tap Continue",
                                                    qrIBAN: "PL12 1000 0111 0100 1000",
                                                    printedIBANs: ["DE89 3704 0044 0532 0130 00"],
                                                    giniColorScheme: Self.makeColorScheme())

        #expect(viewModel.title == "To continue, select one of the IBANs")
        #expect(viewModel.qrRowTitle == "In the QR code")
        #expect(viewModel.printedRowTitle == "Printed on the document")
        #expect(viewModel.footerHint == "You can still check the IBAN on the next screen.")
        #expect(viewModel.continueCTA == "Continue")
        #expect(viewModel.validationErrorMessage == "Select an IBAN to continue")
        #expect(viewModel.continueHintWhenNoSelection == "Select an IBAN to continue, then tap Continue")
        #expect(viewModel.qrIBAN == "PL12 1000 0111 0100 1000")
    }

    @Test("printedIBANs order is preserved exactly as the caller supplied it")
    func initPreservesPrintedIBANsOrder() {
        guard #available(iOS 16.0, *) else { return }
        let printed = ["DE89 3704 0044 0532 0130 00",
                       "DE02 1203 0000 0000 2020 51",
                       "GB29 NWBK 6016 1331 9268 19"]

        let viewModel = IBANSelectionSheetViewModel(title: "t",
                                                    qrRowTitle: "q",
                                                    printedRowTitle: "p",
                                                    footerHint: "f",
                                                    continueCTA: "c",
                                                    validationErrorMessage: "v",
                                                    continueHintWhenNoSelection: "h",
                                                    qrIBAN: "QR",
                                                    printedIBANs: printed,
                                                    giniColorScheme: Self.makeColorScheme())

        #expect(viewModel.printedIBANs == printed)
    }

    @Test("Single printed IBAN is accepted")
    func initAcceptsSinglePrintedIBAN() {
        guard #available(iOS 16.0, *) else { return }
        let viewModel = IBANSelectionSheetViewModel(title: "t",
                                                    qrRowTitle: "q",
                                                    printedRowTitle: "p",
                                                    footerHint: "f",
                                                    continueCTA: "c",
                                                    validationErrorMessage: "v",
                                                    continueHintWhenNoSelection: "h",
                                                    qrIBAN: "QR",
                                                    printedIBANs: ["DE89 3704 0044 0532 0130 00"],
                                                    giniColorScheme: Self.makeColorScheme())

        #expect(viewModel.printedIBANs.count == 1)
        #expect(viewModel.printedIBANs.first == "DE89 3704 0044 0532 0130 00")
    }

    @Test("init passes sheet and row fonts through by identity")
    func initPassesThroughSheetAndRowFonts() {
        guard #available(iOS 16.0, *) else { return }
        let sheetTitleFont = Self.sentinelFont(size: 42)
        let sheetValidationFont = Self.sentinelFont(size: 43)
        let sheetFooterFont = Self.sentinelFont(size: 44)
        let rowTitleFont = Self.sentinelFont(size: 11)
        let rowContentFont = Self.sentinelFont(size: 12)
        let rowFooterFont = Self.sentinelFont(size: 13)

        let viewModel = IBANSelectionSheetViewModel(title: "t",
                                                    qrRowTitle: "q",
                                                    printedRowTitle: "p",
                                                    footerHint: "f",
                                                    continueCTA: "c",
                                                    validationErrorMessage: "v",
                                                    continueHintWhenNoSelection: "h",
                                                    qrIBAN: "QR",
                                                    printedIBANs: ["P1"],
                                                    giniColorScheme: Self.makeColorScheme(),
                                                    rowFonts: GiniOptionRow.FontConfiguration(title: rowTitleFont,
                                                                                              content: rowContentFont,
                                                                                              footer: rowFooterFont),
                                                    sheetFonts: IBANSelectionSheetViewModel.FontConfig(title: sheetTitleFont,
                                                                                                      validationError: sheetValidationFont,
                                                                                                      footerHint: sheetFooterFont))

        #expect(viewModel.sheetFonts.title === sheetTitleFont)
        #expect(viewModel.sheetFonts.validationError === sheetValidationFont)
        #expect(viewModel.sheetFonts.footerHint === sheetFooterFont)
        #expect(viewModel.rowFonts.title === rowTitleFont)
        #expect(viewModel.rowFonts.content === rowContentFont)
        #expect(viewModel.rowFonts.footer === rowFooterFont)
    }
}

@Suite("IBANChoice")
struct IBANChoiceTests {

    @Test("iban property returns the associated value for both cases",
          arguments: [
            (IBANChoice.qr(iban: "QR_VALUE"), "QR_VALUE"),
            (IBANChoice.printed(iban: "PRINTED_VALUE"), "PRINTED_VALUE")
          ])
    func ibanPropertyReturnsAssociatedValue(input: IBANChoice,
                                             expected: String) {
        #expect(input.iban == expected)
    }

    @Test("qr(iban:) and printed(iban:) with the same value are not equal")
    func qrAndPrintedWithSameValueAreDistinct() {
        let qr = IBANChoice.qr(iban: "SAME")
        let printed = IBANChoice.printed(iban: "SAME")
        #expect(qr != printed)
    }
}

/**
 Pure state transitions behind `IBANSelectionSheet` — factored out of the
 view so they can be tested without a view hosting harness.
 */
@Suite("IBANSelectionSheetState")
struct IBANSelectionSheetStateTests {

    private static let qr: IBANChoice = .qr(iban: "QR_VALUE")
    private static let printed: IBANChoice = .printed(iban: "PRINTED_VALUE")

    @Test("variant returns .error for every row while the validation flag is on")
    func variantReturnsErrorWhileValidationFlagOn() {
        guard #available(iOS 16.0, *) else { return }
        #expect(IBANSelectionSheetState.variant(for: Self.qr,
                                                 selection: nil,
                                                 showValidationError: true) == .radio(.error))
        #expect(IBANSelectionSheetState.variant(for: Self.printed,
                                                 selection: Self.qr,
                                                 showValidationError: true) == .radio(.error))
    }

    @Test("variant returns .selected only for the matching choice")
    func variantReturnsSelectedForMatch() {
        guard #available(iOS 16.0, *) else { return }
        #expect(IBANSelectionSheetState.variant(for: Self.qr,
                                                 selection: Self.qr,
                                                 showValidationError: false) == .radio(.selected))
        #expect(IBANSelectionSheetState.variant(for: Self.printed,
                                                 selection: Self.qr,
                                                 showValidationError: false) == .radio(.unselected))
    }

    @Test("variant returns .unselected when nothing is selected")
    func variantReturnsUnselectedByDefault() {
        guard #available(iOS 16.0, *) else { return }
        #expect(IBANSelectionSheetState.variant(for: Self.qr,
                                                 selection: nil,
                                                 showValidationError: false) == .radio(.unselected))
    }

    @Test("select(_:) returns the new selection and clears the validation flag")
    func selectClearsValidationFlag() {
        guard #available(iOS 16.0, *) else { return }
        let (sel, err) = IBANSelectionSheetState.select(Self.printed,
                                                         currentSelection: nil,
                                                         showValidationError: true)
        #expect(sel == Self.printed)
        #expect(err == false)
    }

    @Test("select(_:) overwrites any prior selection")
    func selectReplacesPriorSelection() {
        guard #available(iOS 16.0, *) else { return }
        let (sel, _) = IBANSelectionSheetState.select(Self.printed,
                                                       currentSelection: Self.qr,
                                                       showValidationError: false)
        #expect(sel == Self.printed)
    }

    @Test("resolveContinueTap returns .confirm when a selection is present")
    func resolveContinueTapConfirmsSelection() {
        guard #available(iOS 16.0, *) else { return }
        let resolution = IBANSelectionSheetState.resolveContinueTap(selection: Self.printed)
        #expect(resolution == .confirm(Self.printed))
    }

    @Test("resolveContinueTap returns .revealError when no selection is present")
    func resolveContinueTapRevealsError() {
        guard #available(iOS 16.0, *) else { return }
        let resolution = IBANSelectionSheetState.resolveContinueTap(selection: nil)
        #expect(resolution == .revealError)
    }
}

/**
 Pin PP-4142's scroll-container invariant: `IBANSelectionSheet.body`
 must wrap `naturalLayout` in a `ScrollView` at every Dynamic Type
 size, not only at accessibility sizes. The previous implementation
 gated the wrap on `dynamicTypeSize.isAccessibilitySize`, which
 clipped the sheet title into the fraud warning content underneath
 on iPhone 15 / iOS 17.2 as soon as the sheet carried four or more
 IBAN rows.
 */
@Suite("IBANSelectionSheet scroll wrap")
struct IBANSelectionSheetScrollWrapTests {

    @Test("Wraps content in a ScrollView at default Dynamic Type so overflow scrolls inside the detent")
    func wrapsInScrollViewAtDefaultDynamicType() {
        #expect(IBANSelectionSheet.shouldWrapContentInScrollView(dynamicTypeSize: .large))
    }

    @Test("Also wraps content at .medium Dynamic Type — the sheet's natural default below .large")
    func wrapsInScrollViewAtMediumDynamicType() {
        #expect(IBANSelectionSheet.shouldWrapContentInScrollView(dynamicTypeSize: .medium))
    }

    @Test("Continues to wrap at accessibility Dynamic Type sizes — accessibility-sized rows can exceed .large too")
    func wrapsInScrollViewAtAccessibilitySize() {
        #expect(IBANSelectionSheet.shouldWrapContentInScrollView(dynamicTypeSize: .accessibility3))
    }
}

/**
 Unit coverage for `FraudWarningContainer.makePickerViewModel(for:)` — the
 seam that resolves an `IBANSelectionSheetViewModel` per fraud content
 variant. Asserts the per-row footer plumbing: footers are present on
 rows whose IBAN country differs from the sender's, and absent otherwise.
 Exact hint text is covered by `FraudWarningViewModel` tests.
 */
@Suite("FraudWarningContainer picker")
struct FraudWarningContainerPickerTests {

    private static let qrIBANPoland = "PL12 1000 0111 0100 1000"
    private static let printedIBANCzechia = "CZ65 0800 0000 1920 0014 5399"
    private static let printedIBANGermany = "DE89 3704 0044 0532 0130 00"

    @Test("combined variant populates qr + printed footers from the sender country")
    func combinedVariantPopulatesFooters() {
        let content = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                   senderCountry: "DE",
                                                   qrIBAN: Self.qrIBANPoland,
                                                   printedIBANs: [Self.printedIBANCzechia])

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM != nil)
        #expect(pickerVM?.qrIBANFooter != nil)
        #expect(pickerVM?.printedIBANFooter(at: 0) != nil)
    }

    @Test("combined variant with matching printed IBAN country returns no footer for that row")
    func combinedVariantWithMatchingPrintedIBANHasNoFooter() {
        let content = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                   senderCountry: "DE",
                                                   qrIBAN: Self.qrIBANPoland,
                                                   printedIBANs: [Self.printedIBANGermany])

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM?.qrIBANFooter != nil)
        #expect(pickerVM?.printedIBANFooter(at: 0) == nil)
    }

    @Test("qrPrinted variant exposes no footers — no sender country to compare against")
    func qrPrintedVariantHasNoFooters() {
        let content = FraudWarningContent.qrPrinted(qrIBAN: Self.qrIBANPoland,
                                                    printedIBANs: [Self.printedIBANCzechia])

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM != nil)
        #expect(pickerVM?.qrIBANFooter == nil)
        #expect(pickerVM?.printedIBANFooter(at: 0) == nil)
    }

    @Test("country variant returns nil — no picker is shown for a single-IBAN fraud warning")
    func countryVariantReturnsNil() {
        let content = FraudWarningContent.country(senderName: "Elektro Brandt GmbH",
                                                  senderCountry: "DE",
                                                  iban: Self.printedIBANCzechia)

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM == nil)
    }

    @Test("qrPrinted variant with multiple printed IBANs plumbs every value into the sheet VM")
    func qrPrintedVariantPlumbsEveryPrintedIBAN() {
        /// PP-4137: the selection sheet already renders N rows — the
        /// container must hand it every printed IBAN rather than the
        /// first one.
        let thirdPrinted = "GB29 NWBK 6016 1331 9268 19"
        let content = FraudWarningContent.qrPrinted(qrIBAN: Self.qrIBANPoland,
                                                    printedIBANs: [Self.printedIBANCzechia,
                                                                   Self.printedIBANGermany,
                                                                   thirdPrinted])

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM?.printedIBANs == [Self.printedIBANCzechia,
                                           Self.printedIBANGermany,
                                           thirdPrinted])
        /// qrPrinted has no sender country — every footer is nil, but the
        /// array still parallels `printedIBANs` so `printedIBANFooter(at:)`
        /// never out-of-bounds.
        #expect(pickerVM?.printedIBANFooters.count == 3)
    }

    @Test("combined variant with multiple printed IBANs resolves one footer per row from the sender country")
    func combinedVariantResolvesFooterPerPrintedIBAN() {
        /// PP-4137: with a sender country of DE and three printed IBANs
        /// (CZ, DE, GB), the country-mismatch hint fires on the CZ and GB
        /// rows and stays nil for the DE row. The sheet relies on this
        /// per-row footer array to draw the inline red hint under the
        /// right IBAN.
        let thirdPrinted = "GB29 NWBK 6016 1331 9268 19"
        let content = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                   senderCountry: "DE",
                                                   qrIBAN: Self.qrIBANPoland,
                                                   printedIBANs: [Self.printedIBANCzechia,
                                                                  Self.printedIBANGermany,
                                                                  thirdPrinted])

        let pickerVM = FraudWarningContainer.makePickerViewModel(for: content)

        #expect(pickerVM?.printedIBANs.count == 3)
        #expect(pickerVM?.printedIBANFooter(at: 0) != nil)
        #expect(pickerVM?.printedIBANFooter(at: 1) == nil)
        #expect(pickerVM?.printedIBANFooter(at: 2) != nil)
    }
}

