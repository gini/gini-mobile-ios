//
//  DemoScreenStrings.swift
//  GiniBankSDKExample
//
//  Created by Valentina Iancu on 13.09.23.
//

import Foundation

enum DemoScreenStrings: Localized {
    case welcomeTitle
    case screenDescription
    case ibanTextFieldPlaceholder
    case photoPaymentButtonTitle
    case alternativeText
    case transactionListButtonTitle
    case alertOk
    case settingsButtonTitle
    case balanceTitle
    case giniLogoLabel
    case featuresTitle
    case poweredBy
    case featureSkontoTitle
    case featureSkontoSubtitle
    case featureReturnsTitle
    case featureReturnsSubtitle
    case featureAttachmentsTitle
    case featureAttachmentsSubtitle
    case transactionsTitle
    case transactionsEmpty
    case seeAll
    case featuresSeeAllHint
    case transactionsSeeAllHint
    case attachmentsAccessibilityPrefix
    case paymentMethodPhoto
    case dateToday
    case dateYesterday
}

extension DemoScreenStrings {
    static var tableName: String? = "DemoScreen"
    
    var localizationKey: String {
        switch self {
            case .welcomeTitle:
                return "welcome.title"
            case .screenDescription:
                return "screen.description"
            case .ibanTextFieldPlaceholder:
                return "iban.textfield.placeholder"
            case .photoPaymentButtonTitle:
                return "photo.payment.button.title"
            case .alternativeText:
                return "alternative.text"
            case .transactionListButtonTitle:
                return "transaction.list.button.title"
            case .alertOk:
                return "gini.bank.example.alert.ok"
            case .settingsButtonTitle:
                return "settings.button.title"
            case .balanceTitle:
                return "balance.title"
            case .giniLogoLabel:
                return "features.gini.logo"
            case .featuresTitle:
                return "features.title"
            case .poweredBy:
                return "features.powered.by"
            case .featureSkontoTitle:
                return "features.skonto.title"
            case .featureSkontoSubtitle:
                return "features.skonto.subtitle"
            case .featureReturnsTitle:
                return "features.returns.title"
            case .featureReturnsSubtitle:
                return "features.returns.subtitle"
            case .featureAttachmentsTitle:
                return "features.attachments.title"
            case .featureAttachmentsSubtitle:
                return "features.attachments.subtitle"
            case .transactionsTitle:
                return "transactions.title"
            case .transactionsEmpty:
                return "transactions.empty"
            case .seeAll:
                return "see.all"
            case .featuresSeeAllHint:
                return "features.see.all.hint"
            case .transactionsSeeAllHint:
                return "transactions.see.all.hint"
            case .attachmentsAccessibilityPrefix:
                return "transactions.attachments.accessibility.prefix"
            case .paymentMethodPhoto:
                return "payment.method.photo"
            case .dateToday:
                return "date.today"
            case .dateYesterday:
                return "date.yesterday"
        }
    }
}
