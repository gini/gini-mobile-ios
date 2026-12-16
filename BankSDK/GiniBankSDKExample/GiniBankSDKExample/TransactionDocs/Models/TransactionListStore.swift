//
//  TransactionListStore.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/** Read access to the transactions persisted by the Photo Payment flow. */
protocol TransactionsLoading {
    /** All stored transactions, newest first. */
    func loadTransactions() -> [Transaction]
}

/**
 File-backed transaction store shared by the home screen and `TransactionListViewController`.

 Wraps the `transaction_list.json` document that `ScreenAPICoordinator` appends to after each
 successful Photo Payment.
 */
struct TransactionListStore: TransactionsLoading {

    /** Name of the JSON document in the app's documents directory. */
    static let fileName = "transaction_list.json"

    private let fileManager: FileManagerHelper

    /** - Parameter fileManager: Reader/writer for the backing file; the shared document by default. */
    init(fileManager: FileManagerHelper = FileManagerHelper(fileName: TransactionListStore.fileName)) {
        self.fileManager = fileManager
    }

    /** Decodes the stored transactions and sorts them newest first. */
    func loadTransactions() -> [Transaction] {
        let transactions: [Transaction] = fileManager.read()
        return transactions.sorted { $0.date > $1.date }
    }

    /** Replaces the stored list, keeping the newest-first order on the next read. */
    func save(_ transactions: [Transaction]) {
        fileManager.write(transactions)
    }
}
