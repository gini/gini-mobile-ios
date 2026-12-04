//
//  UITestFraudFixture.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Test-side mirror of the app-target `UITestFraudFixture`
 (`UITestMockBackend.swift`). Values must stay byte-identical — the UI-test
 target can't import the example app's internal types.
 */
enum UITestFraudFixture {
    static let paymentRecipient = "Fraud Mock Sender GmbH"
    static let paymentPurpose = "Fraud UI test invoice"
    static let amount = "42.00:EUR"

    /** QR-code IBAN used across fraud scenarios. */
    static let qrIBAN = "PL12 1000 0111 0100 1000"
    /** Primary printed IBAN (country-matched with the sender). */
    static let printedIBAN = "DE89 3704 0044 0532 0130 00"
    /** Additional printed IBANs for the "several printed IBANs" scenario. */
    static let additionalPrintedIBANs = [
        "DE02 1203 0000 0000 2020 51",
        "GB29 NWBK 6016 1331 9268 19"
    ]
    /** ISO country code for the payment recipient. */
    static let senderCountry = "DE"
}
