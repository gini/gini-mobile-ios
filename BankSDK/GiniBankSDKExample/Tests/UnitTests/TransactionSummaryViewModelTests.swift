//
//  TransactionSummaryViewModelTests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import Testing
@testable import GiniBankSDKExample
@testable import GiniBankAPILibrary

/**
 Covers `DefaultTransactionSummaryViewModel`: amount/field split, display order and titles,
 edit propagation to the underlying `Extraction` objects and amount formatting.
 */
@Suite("DefaultTransactionSummaryViewModel")
struct TransactionSummaryViewModelTests {

    private static let editableFields = ["paymentRecipient": "companyname",
                                         "paymentReference": "reference",
                                         "iban": "iban",
                                         "amountToPay": "amount"]

    private func makeExtractions() -> [Extraction] {
        ["paymentReference": "Invoice #12345",
         "iban": "GE33 0006 1005 1978 6457 8413 26",
         "amountToPay": "3500.00:EUR",
         "bic": "ISBKTRIS",
         "paymentRecipient": "ACME GmbH"].map { name, value in
            Extraction(box: nil,
                       candidates: nil,
                       entity: name,
                       value: value,
                       name: name)
        }
    }

    @Test("Amount is split out of the field list and fields follow the display order")
    func amountAndFieldOrder() throws {
        let sut = DefaultTransactionSummaryViewModel(extractions: makeExtractions(),
                                                     editableFields: Self.editableFields,
                                                     isCrossBorderPayment: false)
        let amountIndex = try #require(sut.amountItemIndex)
        #expect(sut.items[amountIndex].name == "amountToPay")
        #expect(!sut.fieldItemIndices.contains(amountIndex))
        #expect(sut.fieldItemIndices.map { sut.items[$0].name } == ["iban", "bic", "paymentReference", "paymentRecipient"])
    }

    @Test("Known extraction names get localized titles, unknown names stay raw")
    func displayTitles() {
        #expect(DefaultTransactionSummaryViewModel.displayTitle(for: "iban") == TransactionSummaryStrings.iban.localized)
        #expect(DefaultTransactionSummaryViewModel.displayTitle(for: "bic") == TransactionSummaryStrings.bic.localized)
        #expect(DefaultTransactionSummaryViewModel.displayTitle(for: "customField") == "customField")
    }

    @Test("SEPA flow marks only the configured fields editable; cross-border marks all")
    func editability() throws {
        let sepa = DefaultTransactionSummaryViewModel(extractions: makeExtractions(),
                                                      editableFields: Self.editableFields,
                                                      isCrossBorderPayment: false)
        let bic = try #require(sepa.items.first { $0.name == "bic" })
        let iban = try #require(sepa.items.first { $0.name == "iban" })
        #expect(bic.isEditable == false)
        #expect(iban.isEditable)

        let crossBorder = DefaultTransactionSummaryViewModel(extractions: makeExtractions(),
                                                             editableFields: [:],
                                                             isCrossBorderPayment: true)
        let allEditable = crossBorder.items.allSatisfy { $0.isEditable }
        #expect(allEditable)
    }

    @Test("Edits propagate to the underlying extraction objects")
    func editPropagation() throws {
        let extractions = makeExtractions()
        let sut = DefaultTransactionSummaryViewModel(extractions: extractions,
                                                     editableFields: Self.editableFields,
                                                     isCrossBorderPayment: false)
        let amountIndex = try #require(sut.amountItemIndex)
        sut.updateValue(at: amountIndex, value: "99.00:EUR")
        #expect(sut.items[amountIndex].value == "99.00:EUR")
        #expect(extractions.first { $0.name == "amountToPay" }?.value == "99.00:EUR")

        sut.updateValue(at: 999, value: "ignored")
    }

    @Test("Amount formatting parses amount:currency and rejects anything else")
    func amountFormatting() throws {
        let sut = DefaultTransactionSummaryViewModel(extractions: [],
                                                     editableFields: [:],
                                                     isCrossBorderPayment: false)
        let formatted = try #require(sut.formattedAmount(from: "3500.00:EUR"))
        #expect(formatted.contains("3") && formatted.contains("500"))
        #expect(sut.formattedAmount(from: "3500.00") == nil)
        #expect(sut.formattedAmount(from: "abc:EUR") == nil)
        #expect(sut.amountItemIndex == nil)
        #expect(sut.fieldItemIndices.isEmpty)
    }
}
