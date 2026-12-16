//
//  TransactionSummaryStrings.swift
//  GiniBankSDKExample
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/** Strings of the "Review transfer" screen, stored in the `DemoScreen` table. */
enum TransactionSummaryStrings: Localized {
    case title
    case cancel
    case cancelHint
    case transferNow
    case amount
    case iban
    case bic
    case reference
    case recipient
    case purpose
    case instantPayment
}

extension TransactionSummaryStrings {
    static var tableName: String? = "DemoScreen"

    var localizationKey: String {
        switch self {
        case .title:
            return "transaction.summary.title"

        case .cancel:
            return "transaction.summary.cancel"

        case .cancelHint:
            return "transaction.summary.cancel.hint"

        case .transferNow:
            return "transaction.summary.transfer.now"

        case .amount:
            return "transaction.summary.field.amount"

        case .iban:
            return "transaction.summary.field.iban"

        case .bic:
            return "transaction.summary.field.bic"

        case .reference:
            return "transaction.summary.field.reference"

        case .recipient:
            return "transaction.summary.field.recipient"

        case .purpose:
            return "transaction.summary.field.purpose"

        case .instantPayment:
            return "transaction.summary.field.instant.payment"
        }
    }
}
