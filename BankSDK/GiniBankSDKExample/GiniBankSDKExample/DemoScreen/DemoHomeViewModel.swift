//
//  DemoHomeViewModel.swift
//  GiniBankSDKExample
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import GiniCaptureSDK
import GiniBankSDK

/**
 Drives `DemoHomeView`, the SwiftUI banking-style home screen used in demos.

 Holds the demo balance, the Gini feature cards and the most recent stored transactions,
 and forwards every user intent to `DemoViewControllerDelegate`, so `AppCoordinator`
 serves both the XIB-based `DemoViewController` and this screen through one protocol.
 */
final class DemoHomeViewModel: ObservableObject {

    /** One card in the horizontally scrolling "Try Gini features" strip. */
    struct Feature: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let systemImage: String
    }

    /** One row in the "Recent transactions" list, derived from a stored `Transaction`. */
    struct TransactionRow: Identifiable {
        let id: String
        let initials: String
        let title: String
        let subtitle: String
        let amountLabel: String
        let attachments: [Attachment]
        let transaction: Transaction

        /** VoiceOver text: amount right after the recipient, attachments announced with context. */
        var accessibilityLabel: String {
            var parts = [title, amountLabel, subtitle]
            if !attachments.isEmpty {
                let names = attachments.map(\.filename).joined(separator: ", ")
                parts.append("\(DemoScreenStrings.attachmentsAccessibilityPrefix.localized) \(names)")
            }
            return parts.joined(separator: ", ")
        }
    }

    /** Receives every user intent; held weakly because `AppCoordinator` owns this screen. */
    weak var delegate: DemoViewControllerDelegate?

    /** Newest stored transactions, capped for the home screen. */
    @Published private(set) var transactions: [TransactionRow] = []

    /** Demo balance, formatted in the current locale. */
    let balanceLabel: String
    /** Demo IBAN shown under the balance. */
    let accountNumber: String
    /** Cards of the "Try Gini features" strip. */
    let features: [Feature]
    /** SDK versions and client id shown in the footer. */
    let metaInformation: String

    private let transactionsLoader: TransactionsLoading
    private let calendar: Calendar
    private let now: () -> Date

    private static let currencyCode = "EUR"
    private static let balanceAmount: Decimal = 14_758.30
    private static let recentTransactionsLimit = 4

    /** VoiceOver text for the balance block. */
    var balanceAccessibilityLabel: String {
        "\(DemoScreenStrings.balanceTitle.localized), \(balanceLabel), \(accountNumber)"
    }

    /**
     - Parameters:
       - clientId: Client id shown in the footer.
       - transactionsLoader: Source of stored transactions; the file store by default.
       - calendar: Calendar used for the "Today"/"Yesterday" labels.
       - now: Reference time for the relative date labels; injectable for tests.
     */
    init(clientId: String?,
         transactionsLoader: TransactionsLoading = TransactionListStore(),
         calendar: Calendar = .current,
         now: @escaping () -> Date = Date.init) {
        self.transactionsLoader = transactionsLoader
        self.calendar = calendar
        self.now = now
        balanceLabel = Self.balanceAmount.formatted(.currency(code: Self.currencyCode))
        accountNumber = "DE00 1234 5467 9882 3456 78"
        features = [
            Feature(id: "skonto",
                    title: DemoScreenStrings.featureSkontoTitle.localized,
                    subtitle: DemoScreenStrings.featureSkontoSubtitle.localized,
                    systemImage: "percent"),
            Feature(id: "returns",
                    title: DemoScreenStrings.featureReturnsTitle.localized,
                    subtitle: DemoScreenStrings.featureReturnsSubtitle.localized,
                    systemImage: "arrow.uturn.backward"),
            Feature(id: "attachments",
                    title: DemoScreenStrings.featureAttachmentsTitle.localized,
                    subtitle: DemoScreenStrings.featureAttachmentsSubtitle.localized,
                    systemImage: "paperclip")
        ]
        metaInformation = "Gini Bank SDK: (\(GiniBankSDKVersion)) / Gini Capture SDK: (\(GiniCaptureSDKVersion))"
            + " / Client id: \(clientId ?? "")"
        reloadTransactions()
    }

    // MARK: - Data

    /** Re-reads the stored transactions and keeps the newest ones for the home screen. */
    func reloadTransactions() {
        transactions = transactionsLoader.loadTransactions()
            .prefix(Self.recentTransactionsLimit)
            .map(makeRow)
    }

    // MARK: - User intents

    /** Starts the Photo Payment flow. */
    func photoPaymentTapped() {
        startSDK(entryPoint: .button)
    }

    /** Every feature card demos the capture flow where that feature appears. */
    func featureTapped(_ feature: Feature) {
        startSDK(entryPoint: .button)
    }

    /** "See all" next to the features also starts the capture flow. */
    func seeAllFeaturesTapped() {
        startSDK(entryPoint: .button)
    }

    /** Opens the example-app settings. */
    func settingsTapped() {
        delegate?.didSelectSettings()
    }

    /** Opens the full transaction list. */
    func seeAllTransactionsTapped() {
        delegate?.didTapTransactionList()
    }

    /** Opens the details of one stored transaction. */
    func transactionTapped(_ row: TransactionRow) {
        delegate?.didSelectTransaction(row.transaction)
    }

    // MARK: - Private

    private func startSDK(entryPoint: GiniConfiguration.GiniEntryPoint) {
        delegate?.didSelectEntryPoint(entryPoint, selfDealloc: SettingsViewModel.shouldCloseSDKAfterTenSeconds)
    }

    private func makeRow(for transaction: Transaction) -> TransactionRow {
        let dateLabel = dateLabel(for: transaction.date)
        return TransactionRow(id: transaction.identifier,
                              initials: transaction.paymentRecipient.acronym(),
                              title: transaction.paymentRecipient,
                              subtitle: "\(dateLabel) · \(DemoScreenStrings.paymentMethodPhoto.localized)",
                              amountLabel: Self.amountLabel(for: transaction.paidAmount),
                              attachments: transaction.attachments,
                              transaction: transaction)
    }

    /**
     Formats the stored `paidAmount` ("84.20 EUR") as a debit in the current locale ("-€84.20").
     Falls back to a plain "-" prefix when the stored value cannot be parsed.
     */
    static func amountLabel(for paidAmount: String) -> String {
        guard !paidAmount.isEmpty else { return "" }
        let parts = paidAmount.split(separator: " ")
        guard parts.count == 2,
              let amount = Decimal(string: String(parts[0])) else {
            return "-" + paidAmount
        }
        return (-amount).formatted(.currency(code: String(parts[1])))
    }

    private func dateLabel(for date: Date) -> String {
        if calendar.isDate(date, inSameDayAs: now()) {
            return DemoScreenStrings.dateToday.localized
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now()),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return DemoScreenStrings.dateYesterday.localized
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
