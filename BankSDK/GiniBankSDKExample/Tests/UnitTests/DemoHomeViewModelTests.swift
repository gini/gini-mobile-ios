//
//  DemoHomeViewModelTests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import Testing
@testable import GiniBankSDKExample
@testable import GiniCaptureSDK

/**
 Covers `DemoHomeViewModel`: mapping of stored transactions to home-screen rows,
 fixture content and routing of every user intent to `DemoViewControllerDelegate`.
 */
@Suite("DemoHomeViewModel")
struct DemoHomeViewModelTests {

    private final class DelegateSpy: DemoViewControllerDelegate {
        var entryPoints: [GiniConfiguration.GiniEntryPoint] = []
        var selfDeallocFlags: [Bool] = []
        var settingsCount = 0
        var transactionListCount = 0
        var selectedTransactions: [Transaction] = []

        func didSelectEntryPoint(_ entryPoint: GiniConfiguration.GiniEntryPoint, selfDealloc: Bool) {
            entryPoints.append(entryPoint)
            selfDeallocFlags.append(selfDealloc)
        }

        func didSelectSettings() {
            settingsCount += 1
        }

        func didTapTransactionList() {
            transactionListCount += 1
        }

        func didSelectTransaction(_ transaction: Transaction) {
            selectedTransactions.append(transaction)
        }
    }

    private struct TransactionsLoaderMock: TransactionsLoading {
        let transactions: [Transaction]

        func loadTransactions() -> [Transaction] {
            transactions
        }
    }

    private final class BundleToken {}

    private static func loadFixture() throws -> [Transaction] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "transaction_list_fixture",
                                                                  withExtension: "json"))
        return try JSONDecoder().decode([Transaction].self, from: Data(contentsOf: url))
    }

    private func makeSUT(transactions: [Transaction]? = nil,
                         clientId: String? = "client-123") throws -> (DemoHomeViewModel, DelegateSpy) {
        let stored = try transactions ?? Self.loadFixture()
        let spy = DelegateSpy()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = stored.first?.date ?? Date()
        let viewModel = DemoHomeViewModel(clientId: clientId,
                                          transactionsLoader: TransactionsLoaderMock(transactions: stored),
                                          calendar: calendar) { now }
        viewModel.delegate = spy
        return (viewModel, spy)
    }

    @Test("Shows at most four stored transactions, newest first")
    func recentTransactionsLimit() throws {
        let (viewModel, _) = try makeSUT()
        #expect(viewModel.transactions.count == 4)
        #expect(viewModel.transactions.map(\.id) == ["tx-city-utilities", "tx-online-shop", "tx-pharmacy", "tx-4"])
    }

    @Test("Rows carry initials, relative date, Photo Payment method and attachments")
    func rowMapping() throws {
        let (viewModel, _) = try makeSUT()
        let first = try #require(viewModel.transactions.first)
        #expect(first.initials == "CU")
        #expect(first.title == "City Utilities")
        #expect(first.subtitle.hasPrefix(DemoScreenStrings.dateToday.localized))
        #expect(first.subtitle.hasSuffix(DemoScreenStrings.paymentMethodPhoto.localized))
        #expect(first.attachments.map(\.filename) == ["IMG_20261215_333.jpg"])

        let second = viewModel.transactions[1]
        #expect(second.subtitle.hasPrefix(DemoScreenStrings.dateYesterday.localized))
        #expect(second.attachments.isEmpty)

        let third = viewModel.transactions[2]
        #expect(third.initials == "P")
        #expect(!third.subtitle.hasPrefix(DemoScreenStrings.dateToday.localized))
        #expect(!third.subtitle.hasPrefix(DemoScreenStrings.dateYesterday.localized))
    }

    @Test("Amounts are rendered as negative currency values, with a raw fallback")
    func amountFormatting() throws {
        let (viewModel, _) = try makeSUT()
        let first = try #require(viewModel.transactions.first)
        #expect(first.amountLabel.contains("84"))
        #expect(first.amountLabel.contains("-") || first.amountLabel.contains("−"))
        #expect(DemoHomeViewModel.amountLabel(for: "unparseable") == "-unparseable")
        #expect(DemoHomeViewModel.amountLabel(for: "").isEmpty)
    }

    @Test("Empty store yields no rows")
    func emptyStore() throws {
        let (viewModel, _) = try makeSUT(transactions: [])
        #expect(viewModel.transactions.isEmpty)
    }

    @Test("Reload picks up newly stored transactions")
    func reload() throws {
        let fixture = try Self.loadFixture()
        let loader = MutableLoader(transactions: [])
        let viewModel = DemoHomeViewModel(clientId: nil,
                                          transactionsLoader: loader,
                                          calendar: .current,
                                          now: Date.init)
        #expect(viewModel.transactions.isEmpty)
        loader.transactions = fixture
        viewModel.reloadTransactions()
        #expect(viewModel.transactions.count == 4)
    }

    private final class MutableLoader: TransactionsLoading {
        var transactions: [Transaction]

        init(transactions: [Transaction]) {
            self.transactions = transactions
        }

        func loadTransactions() -> [Transaction] {
            transactions
        }
    }

    @Test("Photo payment, feature cards and See all features start the SDK with the button entry point")
    func sdkEntryPoints() throws {
        let (viewModel, spy) = try makeSUT()
        viewModel.photoPaymentTapped()
        viewModel.featureTapped(try #require(viewModel.features.first))
        viewModel.seeAllFeaturesTapped()
        #expect(spy.entryPoints == [.button, .button, .button])
        #expect(spy.selfDeallocFlags.allSatisfy { $0 == SettingsViewModel.shouldCloseSDKAfterTenSeconds })
    }

    @Test("Settings, See all transactions and row taps are forwarded to the delegate")
    func navigationIntents() throws {
        let (viewModel, spy) = try makeSUT()
        viewModel.settingsTapped()
        viewModel.seeAllTransactionsTapped()
        viewModel.transactionTapped(try #require(viewModel.transactions.first))
        #expect(spy.settingsCount == 1)
        #expect(spy.transactionListCount == 1)
        #expect(spy.selectedTransactions.map(\.identifier) == ["tx-city-utilities"])
    }

    @Test("Fixture content: balance, features and meta information")
    func staticContent() throws {
        let (viewModel, _) = try makeSUT(clientId: "client-123")
        #expect(!viewModel.balanceLabel.contains("-"))
        #expect(viewModel.features.count == 3)
        #expect(viewModel.balanceAccessibilityLabel.contains(viewModel.balanceLabel))
        #expect(viewModel.metaInformation.contains("client-123"))
        #expect(viewModel.metaInformation.contains("Gini Bank SDK"))
        #expect(viewModel.metaInformation.contains("Gini Capture SDK"))
    }
}
