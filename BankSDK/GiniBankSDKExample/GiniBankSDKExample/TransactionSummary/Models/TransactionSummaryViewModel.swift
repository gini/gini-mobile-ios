//
//  TransactionSummaryViewModel.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import GiniBankAPILibrary

protocol TransactionSummaryViewModel {
    /** Every extraction row, sorted by extraction name. Indices are stable for `updateValue(at:value:)`. */
    var items: [ExtractionViewData] { get }
    /** Index into `items` of the amount extraction, rendered in the header instead of the field list. */
    var amountItemIndex: Int? { get }
    /** Indices into `items` rendered as labelled fields, in display order. */
    var fieldItemIndices: [Int] { get }
    var isCrossBorderPayment: Bool { get }
    func updateValue(at index: Int,
                     value: String)
    /** Localized amount ("3.500,00 €") for a raw `amountToPay` value ("3500.00:EUR"); `nil` when unparsable. */
    func formattedAmount(from rawValue: String) -> String?
}

final class DefaultTransactionSummaryViewModel: TransactionSummaryViewModel {

    private(set) var items: [ExtractionViewData] = []
    let isCrossBorderPayment: Bool
    let amountItemIndex: Int?
    let fieldItemIndices: [Int]

    /**
     Sorted references to the underlying `Extraction` objects.
     Mutating `.value` here propagates back to the coordinator's array via class reference.
     */
    private let sortedExtractions: [Extraction]

    private static let amountExtractionName = "amountToPay"

    /** Display order of the known extractions; unknown names follow alphabetically. */
    private static let fieldOrder = ["iban", "bic", "paymentReference", "paymentRecipient",
                                     "paymentPurpose", "instantPayment"]

    init(extractions: [Extraction],
         editableFields: [String: String],
         isCrossBorderPayment: Bool) {
        self.isCrossBorderPayment = isCrossBorderPayment
        self.sortedExtractions = extractions.sorted { ($0.name ?? "") < ($1.name ?? "") }
        let items = sortedExtractions.map { extraction in
            let name = extraction.name ?? ""
            let isEditable = isCrossBorderPayment || editableFields[name] != nil
            return ExtractionViewData(title: Self.displayTitle(for: name),
                                      value: extraction.value,
                                      isEditable: isEditable,
                                      name: extraction.name)
        }
        let amountItemIndex = items.firstIndex { $0.name == Self.amountExtractionName }
        self.items = items
        self.amountItemIndex = amountItemIndex
        fieldItemIndices = items.indices
            .filter { $0 != amountItemIndex }
            .sorted { lhs, rhs in
                let lhsRank = Self.fieldOrder.firstIndex(of: items[lhs].name ?? "") ?? Self.fieldOrder.count
                let rhsRank = Self.fieldOrder.firstIndex(of: items[rhs].name ?? "") ?? Self.fieldOrder.count
                return lhsRank == rhsRank ? lhs < rhs : lhsRank < rhsRank
            }
    }

    func updateValue(at index: Int,
                     value: String) {
        guard items.indices.contains(index) else { return }
        items[index].value = value
        /// Mutate the underlying `Extraction` class so the coordinator's extractedResults
        /// array reflects the user's edit without requiring any additional callback.
        sortedExtractions[index].value = value
    }

    func formattedAmount(from rawValue: String) -> String? {
        let parts = rawValue.split(separator: ":")
        guard parts.count == 2,
              let amount = Decimal(string: String(parts[0])) else {
            return nil
        }
        return amount.formatted(.currency(code: String(parts[1])))
    }

    /** Human-readable label for the known SEPA extraction names; raw name otherwise. */
    static func displayTitle(for name: String) -> String {
        switch name {
        case amountExtractionName:
            return TransactionSummaryStrings.amount.localized

        case "iban":
            return TransactionSummaryStrings.iban.localized

        case "bic":
            return TransactionSummaryStrings.bic.localized

        case "paymentReference":
            return TransactionSummaryStrings.reference.localized

        case "paymentRecipient":
            return TransactionSummaryStrings.recipient.localized

        case "paymentPurpose":
            return TransactionSummaryStrings.purpose.localized

        case "instantPayment":
            return TransactionSummaryStrings.instantPayment.localized

        default:
            return name
        }
    }
}
