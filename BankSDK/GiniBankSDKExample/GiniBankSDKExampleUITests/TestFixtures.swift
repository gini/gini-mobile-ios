//
//  TestFixtures.swift
//  GiniBankSDKExampleUITests
//
//  Copyright © 2025 Gini GmbH. All rights reserved.
//

import Foundation

/**
 Central registry of document fixtures used across UI tests. Add new fixtures here
 instead of hard-coding filenames in individual tests.

 - `Files`: names without extension — imported via the Files app (On My iPhone → Downloads).
 - `Camera`: names with `.png` — injected via BrowserStack camera, or used as the Files-import
   lookup key locally (extension stripped by `provideImageAndReachReviewScreen`). Place BS media
   in `TestSamples/TestSamplesForBS/` and upload via `bs_build_and_upload.sh`.
 */
enum TestFixtures {

    // MARK: - Files app documents (no extension)

    enum Files {

        // MARK: CX / Cross-border

        /**
         CX-compatible invoice with `crossBorderPayment` extractions.
         Used in Skonto/RA suppression, Transaction Summary, and Feature Flags tests.
         */
        static let cxInvoice = "cx_invoice"

        /**
         Non-invoice document that produces no payment extractions — neither
         `crossBorderPayment` extractions in CX mode nor SEPA extractions in the
         default flow. Used in the CX No-Results screen tests and the SEPA
         No-Results smoke journey.
         */
        static let noResultsInvoice = "no_results_invoice"

        /**
         Multi-page CX invoice PDF.
         */
        static let cxMultiPageInvoicePDF = "cx_invoice_multi_page"

        /**
         First page of a multi-page CX invoice PDF.
         */
        static let cxMultiPageInvoicePage1 = "multi_page_invoice_CX_page1"

        /**
         Second page of a multi-page CX invoice.
         */
        static let cxMultiPageInvoicePage2 = "multi_page_invoice_CX_page2"

        // MARK: SEPA

        /**
         Standard SEPA invoice used in SEPA regression tests.
         */
        static let sepaInvoice = "sepa_invoice"

        /**
         SEPA invoice that triggers the AlreadyPaid warning.
         */
        static let sepaAlreadyPaid = "sepa_already_paid"

        /**
         Synthetic invoice extracting `paymentDueDate = 2028-09-01` + `paymentState = ToBePaid`.
         Refresh before mid-2028 and update `PaymentHintFlowUITests.FIXTURE_DUE_DATE`.
         */
        static let invoiceFutureDue = "invoice_future_due"

        /**
         Synthetic invoice with no `paymentDueDate` (still `paymentState = ToBePaid`).
         Used to verify sheet suppression.
         */
        static let invoiceNoDueDate = "invoice_no_due_date"

        // MARK: Skonto

        /**
         Invoice with a valid (future) Skonto discount.
         */
        static let skontoValid = "skonto_valid"

        /**
         Invoice with an expired Skonto discount date.
         */
        static let skontoPast = "skonto_past"

        /**
         OTTO invoice with its date moved to 15.08.2028: 2 line items plus a 3 % Skonto
         (105.20 EUR, 102.04 EUR after Skonto), so the Return Assistant opens with a Skonto row.
         The API drops an expired Skonto — refresh the date before mid-2028. Shared with Android.
         */
        static let raSkontoValid2028 = "ra_skonto_valid_2028"

        // MARK: Credit Note

        /**
         Credit note document — the backend classifies it as `businessDocType == "creditnote"`,
         which triggers the Credit Note Warning bottom sheet.
         */
        static let creditNote = "credit_note"

        // MARK: Return Assistant

        /**
         Invoice with line items that trigger the Return Assistant flow.
         */
        static let returnAssistant = "return_asistant"

        // MARK: Fraud prevention warnings

        /**
         Invoice whose QR-code IBAN differs from the IBAN printed on the document.
         Triggers the fraud warning's `.qrPrinted` variant.
         */
        static let fraudQRIBANMismatch = "fraud_qr_iban_mismatch"

        /**
         Invoice whose IBAN country differs from the payment recipient's country.
         Triggers the fraud warning's `.country` variant.
         */
        static let fraudCountryMismatch = "fraud_country_mismatch"

        /**
         Invoice with both signals present — QR-vs-printed IBAN mismatch and a
         country-mismatched IBAN. Triggers the fraud warning's `.combined` variant.
         */
        static let fraudCombinedMismatch = "fraud_combined_mismatch"

        // MARK: General

        /**
         Generic test image for review screen and transaction docs tests.
         */
        static let testImage = "test_image"
    }

    // MARK: - Camera injection images (with .png extension)

    enum Camera {

        /**
         CX invoice with Swift/ACH routing details and `crossBorderPayment` extractions.
         */
        static let cxInvoice = "Swift_AccNo_routing_DOLL.png"

        /**
         Standard SEPA Photopayment invoice.
         Produces no CX extractions in CX mode — used for No-Results flow.
         */
        static let ppInvoice = "Photopayment_Invoice1.png"

        /**
         Image containing a QR code payment.
         Used to verify QR processing is suppressed in CX mode.
         Prerequisite: add `QR_Code_Payment.png` to `TestSamples/TestSamplesForBS/`.
         */
        static let qrCodePayment = "QR_Code_Payment.png"
    }

    // MARK: - Extraction names

    enum Extractions {

        /**
         The amount to pay, as shown on the transaction summary screen.
         */
        static let amountToPay = "amountToPay"
    }

    // MARK: - Mock backend (`UITestMockBackend` in the example app)

    enum MockBackend {

        /**
         Launch argument selecting a `UITestMockScenario`.
         */
        static let scenarioArgument = "-UITestMockScenario"

        /**
         Launch argument overriding client configuration flags, e.g. `"flagA=true,flagB=false"`.
         */
        static let clientConfigArgument = "-UITestMockClientConfig"

        /**
         Client configuration with Skonto and the Return Assistant on.
         */
        static let skontoAndReturnAssistantEnabled = "skontoEnabled=true,returnAssistantEnabled=true"
    }

    /**
     `UITestMockScenario` names of the Skonto + Return Assistant date edge cases.
     */
    enum SkontoReturnAssistantScenario {
        static let cashOnly = "skontoReturnAssistantCashOnly"
        static let expiresToday = "skontoReturnAssistantExpiresToday"
        static let expired = "skontoReturnAssistantExpired"
        static let cashToday = "skontoReturnAssistantCashToday"
    }

    /**
     Values served by the `skontoReturnAssistant*` scenarios. Mirrors `UITestMockSkontoData`
     in the example app — keep both in sync.
     */
    enum SkontoReturnAssistantMock {
        static let percent = 3
        static let cashOnlyRemainingDays = 14
    }

    // MARK: - Expected values of document fixtures

    /**
     An amount as the Bank SDK displays it: the device's number format with two decimals,
     followed by "EUR" (`Price.localizedStringWithCurrencyCode`), e.g. `"1.26"` → `"1,26 EUR"`
     on a German-region device and `"1.26 EUR"` on a US one. The UI test runs on the same
     device as the app, so `Locale.current` matches.
     - Parameter amount: The amount with a `.` decimal separator, e.g. `"102.04"`.
     */
    static func displayedEUR(_ amount: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let value = NSDecimalNumber(string: amount, locale: Locale(identifier: "en_US_POSIX"))
        return "\(formatter.string(from: value) ?? amount) EUR"
    }

    /**
     What the real API extracts from `Files.raSkontoValid2028`.
     */
    enum RaSkontoValid2028 {
        static let percent = 3
        static let amountToPay = "105.20"
        static let amountAfterSkonto = "102.04"
        static let savedAmount = "3.16"
    }
}


