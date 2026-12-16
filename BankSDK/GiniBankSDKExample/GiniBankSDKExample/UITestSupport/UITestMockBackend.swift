//
//  UITestMockBackend.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import UIKit
import GiniBankAPILibrary
import GiniCaptureSDK

// UI-test scaffolding — never compiled into Release builds.
#if DEBUG

/**
 Mock backend for deterministic UI tests. Activates via launch arguments:

     app.launchArguments += ["-UITestMockScenario", "creditNote",
                             "-UITestMockClientConfig", "flagA=true,flagB=false"]

 Unknown scenario names or flag keys trap via `preconditionFailure`.
 */

/**
 Named analysis outcomes served by `UITestMockBackend`.
 */
enum UITestMockScenario: String {

    /**
     A credit note: filled payment fields plus the `businessDocType == "creditnote"`
     marker the SDK's credit note gate checks.
     */
    case creditNote

    /**
     A plain invoice: same payment fields, no document-type marker, no feature
     screens (no line items, no discounts).
     */
    case invoice

    /**
     The analysis request fails — drives the SDK's error screen deterministically.
     */
    case analysisError

    /**
     Invoice with line items (Return Assistant) and a bank-transfer Skonto that
     expires today — the "pay today" edge case.
     */
    case skontoReturnAssistantExpiresToday

    /**
     Invoice with line items and a Skonto whose deadline was yesterday — the
     "expired" edge case. The real API drops such a Skonto, so only the mock can serve it.
     */
    case skontoReturnAssistantExpired

    /**
     Invoice with line items and a cash-only Skonto that is still valid for
     `UITestMockSkontoData.cashOnlyRemainingDays` days.
     */
    case skontoReturnAssistantCashOnly

    /**
     Invoice with line items and a cash-only Skonto that expires today.
     */
    case skontoReturnAssistantCashToday

    /**
     Fraud: QR-code IBAN differs from the printed IBAN (no sender country).
     Backed by a canned `QR_PRINTED_IBAN_MISMATCH` fraud signal.
     */
    case fraudQRPrintedIBANMismatch

    /**
     Fraud: IBAN country differs from the payment recipient's country.
     Backed by a canned `IBAN_COUNTRY_MISMATCH` fraud signal.
     */
    case fraudCountryMismatch

    /**
     Fraud: both `QR_PRINTED_IBAN_MISMATCH` and `IBAN_COUNTRY_MISMATCH` signals
     present — drives the combined warning variant.
     */
    case fraudCombinedMismatch

    /**
     Fraud edge: QR signal present but there is no second printed IBAN to
     contrast against. `FraudWarningIBANResolver` must suppress the warning.
     */
    case fraudQRWithoutPrinted

    /**
     Fraud edge: `fraudSignals` contains a signal with an unknown `signalCode`.
     `FraudSignalMapper` must drop it and the warning must stay suppressed.
     */
    case fraudUnknownSignalCode

    /**
     Fraud edge: the backend delivers a plain invoice with no `fraudSignals`
     field at all. No warning must appear.
     */
    case fraudMissingSignals

    /**
     Fraud + Skonto: QR IBAN mismatch together with Skonto terms. Exercises
     the pre-routing fraud warning gate before the Skonto screen.
     */
    case fraudQRPrintedWithSkonto

    /**
     Fraud + Return Assistant: QR IBAN mismatch with line items. Exercises
     the pre-routing fraud warning gate before the Return Assistant screen.
     */
    case fraudQRPrintedWithReturnAssistant

    /**
     Fraud: QR-vs-printed with multiple printed IBAN candidates in the
     extractions. Drives the "several printed IBANs" IBAN selection sheet
     variant.
     */
    case fraudSeveralPrintedIBANs

    /**
     The canned outcome delivered by `analyse`.
     */
    var analysisOutcome: Result<ExtractionResult, GiniError> {
        switch self {
        case .creditNote:
            return .success(UITestMockBackend.extractionResult(withBusinessDocType: "creditnote"))
        case .invoice:
            return .success(UITestMockBackend.extractionResult(withBusinessDocType: nil))
        case .analysisError:
            return .failure(.noResponse)
        case .skontoReturnAssistantExpiresToday:
            return .success(UITestMockBackend.skontoReturnAssistantResult(remainingDays: 0,
                                                                          paymentMethod: "Unspecified"))
        case .skontoReturnAssistantExpired:
            return .success(UITestMockBackend.skontoReturnAssistantResult(remainingDays: -1,
                                                                          paymentMethod: "Unspecified"))
        case .skontoReturnAssistantCashOnly:
            let days = UITestMockSkontoData.cashOnlyRemainingDays
            return .success(UITestMockBackend.skontoReturnAssistantResult(remainingDays: days,
                                                                          paymentMethod: "Cash"))
        case .skontoReturnAssistantCashToday:
            return .success(UITestMockBackend.skontoReturnAssistantResult(remainingDays: 0,
                                                                          paymentMethod: "Cash"))
        case .fraudQRPrintedIBANMismatch:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .qrPrinted))
        case .fraudCountryMismatch:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .countryOnly))
        case .fraudCombinedMismatch:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .combined))
        case .fraudQRWithoutPrinted:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .qrWithoutPrinted))
        case .fraudUnknownSignalCode:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .unknownSignalCode))
        case .fraudMissingSignals:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .missingSignals))
        case .fraudQRPrintedWithSkonto:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .qrPrintedWithSkonto))
        case .fraudQRPrintedWithReturnAssistant:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .qrPrintedWithReturnAssistant))
        case .fraudSeveralPrintedIBANs:
            return .success(UITestMockBackend.fraudExtractionResult(scenario: .severalPrinted))
        }
    }
}

/**
 Canonical fraud fixtures used by `UITestMockScenario`. Centralised so content
 assertions in the fraud tests reference stable values (IBANs, sender, country),
 rather than hard-coding them in each test.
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
    /**
     ISO country code for the payment recipient. `DE` matches `printedIBAN`
     and differs from `qrIBAN` (PL) so country-only scenarios light up.
     */
    static let senderCountry = "DE"
}

/**
 The mock service implementing both SDK networking protocols, driven by launch arguments.
 */
final class UITestMockBackend {

    /**
     The scenario whose canned outcome `analyse` delivers.
     */
    private let scenario: UITestMockScenario

    /**
     Flag overrides applied over the all-false baseline `ClientConfiguration`.
     */
    private let clientConfigurationOverrides: [String: Bool]

    /**
     Screen names delivered as `ClientConfiguration.ingredientBrandScreens`.
     Empty means the ingredient-brand flag is off. Populated from
     `-UITestMockIngredientBrandScreens "Analysis"` (comma-separated).
     */
    private let ingredientBrandScreens: [String]

    /**
     Optional delay applied inside `analyse` before completing. Keeps the
     Analysis screen visible long enough to assert loading-state elements —
     the synchronous mock otherwise replaces it before XCUITest queries it.
     Populated from `-UITestMockAnalysisDelaySeconds "5.0"`; default 0.
     */
    private let analysisDelay: TimeInterval

    /**
     The single fake API document handed back for every upload/analysis.
     */
    private let mockDocument: Document

    init(scenario: UITestMockScenario,
         clientConfigurationOverrides: [String: Bool],
         ingredientBrandScreens: [String],
         analysisDelay: TimeInterval) {
        self.scenario = scenario
        self.clientConfigurationOverrides = clientConfigurationOverrides
        self.ingredientBrandScreens = ingredientBrandScreens
        self.analysisDelay = analysisDelay

        /// The literal is known-valid; force-unwrap so any future breakage fails
        /// loudly instead of silently rerouting tests to a `.noResponse` fallback.
        let url = URL(string: "https://pay-api.gini.net/documents/ui-test-mock-0000")!
        let links = Document.Links(giniAPIDocumentURL: url)
        mockDocument = Document(creationDate: Date(),
                                id: "ui-test-mock-0000",
                                name: "uiTestMockDocument",
                                links: links,
                                sourceClassification: .scanned)
    }

    /**
     Creates the mock backend when the `-UITestMockScenario` launch argument is present.
     - Returns: A configured instance, or `nil` outside mock-backend UI test runs.
     */
    static func fromLaunchArguments() -> UITestMockBackend? {
        guard let scenarioName = UserDefaults.standard.string(forKey: "UITestMockScenario") else {
            return nil
        }
        guard let scenario = UITestMockScenario(rawValue: scenarioName) else {
            /// A typo'd scenario would otherwise silently test the wrong behaviour.
            preconditionFailure("Unknown UITestMockScenario: \(scenarioName)")
        }
        let overridesString = UserDefaults.standard.string(forKey: "UITestMockClientConfig")
        let ingredientBrandScreensString = UserDefaults.standard.string(forKey: "UITestMockIngredientBrandScreens")
        let analysisDelayString = UserDefaults.standard.string(forKey: "UITestMockAnalysisDelaySeconds")
        return UITestMockBackend(scenario: scenario,
                                 clientConfigurationOverrides: parseClientConfigurationOverrides(from: overridesString),
                                 ingredientBrandScreens: parseIngredientBrandScreens(from: ingredientBrandScreensString),
                                 analysisDelay: parseAnalysisDelay(from: analysisDelayString))
    }

    /**
     Parses `"Analysis,Something"` into a `[String]`. Empty / nil yields an empty array.
     Whitespace around each entry is trimmed; empty entries are dropped.
     */
    private static func parseIngredientBrandScreens(from string: String?) -> [String] {
        guard let string, !string.isEmpty else { return [] }
        return string
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /**
     Parses `"5.0"` into a `TimeInterval`. Empty / nil / unparseable yields 0.
     A negative value traps loudly — signals a typo rather than testing zero delay silently.
     */
    private static func parseAnalysisDelay(from string: String?) -> TimeInterval {
        guard let string, !string.isEmpty else { return 0 }
        guard let value = TimeInterval(string) else {
            preconditionFailure("Invalid UITestMockAnalysisDelaySeconds: \(string)")
        }
        guard value >= 0 else {
            preconditionFailure("UITestMockAnalysisDelaySeconds must be non-negative: \(value)")
        }
        return value
    }

    // MARK: - Client configuration assembly

    /**
     Every overridable `ClientConfiguration` flag key.
     */
    private static let knownConfigurationFlags: Set<String> = [
        "userJourneyAnalyticsEnabled",
        "skontoEnabled",
        "returnAssistantEnabled",
        "transactionDocsEnabled",
        "instantPaymentEnabled",
        "qrCodeEducationEnabled",
        "eInvoiceEnabled",
        "savePhotosLocallyEnabled",
        "alreadyPaidHintEnabled",
        "paymentDueHintEnabled",
        "creditNoteHintEnabled",
        "paymentScheduleHintEnabled",
        "unsupportedQRCodeWarningEnabled",
        "weroQRCodeScanningEnabled",
        "fraudSignalsEnabled"
    ]

    /**
     Parses `"flagA=true,flagB=false"` into flag overrides, validating every key
     and value against the known `ClientConfiguration` flags.
     - Parameters:
       - string: The raw launch-argument value; `nil` or empty yields no overrides.
     - Returns: The parsed overrides; an invalid entry traps via `preconditionFailure`.
     */
    private static func parseClientConfigurationOverrides(from string: String?) -> [String: Bool] {
        guard let string, !string.isEmpty else { return [:] }
        var overrides: [String: Bool] = [:]
        for entry in string.split(separator: ",") {
            let pair = entry.split(separator: "=", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard pair.count == 2,
                  knownConfigurationFlags.contains(pair[0]),
                  let value = Bool(pair[1]) else {
                /// A typo'd flag would otherwise silently test the wrong configuration.
                preconditionFailure("Invalid UITestMockClientConfig entry: \(entry)")
            }
            overrides[pair[0]] = value
        }
        return overrides
    }

    /**
     Reads an overridden flag value, defaulting to false when not overridden.
     - Parameters:
       - key: The `ClientConfiguration` flag name.
     - Returns: The effective flag value.
     */
    private func flag(_ key: String) -> Bool {
        clientConfigurationOverrides[key] ?? false
    }

    // MARK: - Canned payloads

    /**
     Builds a filled payment-extraction payload, optionally marked with a business
     document type (e.g. `"creditnote"`).
     - Parameters:
       - businessDocType: The `businessDocType` extraction value, or `nil` to omit it.
     - Returns: The canned extraction result.
     */
    static func extractionResult(withBusinessDocType businessDocType: String?) -> ExtractionResult {
        var extractions = [
            Extraction(box: nil,
                       candidates: "ibans",
                       entity: "iban",
                       value: "DE74700500000000028273",
                       name: "iban"),
            Extraction(box: nil,
                       candidates: nil,
                       entity: "text",
                       value: "UI Test Recipient GmbH",
                       name: "paymentRecipient"),
            Extraction(box: nil,
                       candidates: nil,
                       entity: "text",
                       value: "Backend mock UI test",
                       name: "paymentPurpose"),
            Extraction(box: nil,
                       candidates: "amounts",
                       entity: "amount",
                       value: "42.00:EUR",
                       name: "amountToPay")
        ]
        if let businessDocType {
            extractions.append(Extraction(box: nil,
                                          candidates: nil,
                                          entity: "text",
                                          value: businessDocType,
                                          name: "businessDocType"))
        }
        return ExtractionResult(extractions: extractions,
                                lineItems: [],
                                candidates: [:])
    }

    /**
     Builds an invoice payload with two line items (Return Assistant) and one Skonto
     discount. The Skonto due date is computed from today (Berlin time, as the SDK
     does), so the edge cases hold on every run — no committed document can do that.
     - Parameters:
       - remainingDays: Days from today to the Skonto due date; 0 = today, negative = expired.
       - paymentMethod: The `skontoPaymentMethod` value, e.g. `"Cash"` or `"Unspecified"`.
     - Returns: The canned extraction result.
     */
    static func skontoReturnAssistantResult(remainingDays: Int,
                                            paymentMethod: String) -> ExtractionResult {
        var extractions = extractionResult(withBusinessDocType: nil).extractions
        extractions.append(Extraction(box: nil,
                                      candidates: nil,
                                      entity: "text",
                                      value: "true",
                                      name: "amountsAreConsistent"))
        let lineItems = [
            lineItem(description: "UI Test Item A", price: UITestMockSkontoData.lineItem1Price),
            lineItem(description: "UI Test Item B", price: UITestMockSkontoData.lineItem2Price)
        ]
        let skontoDiscount = [
            Extraction(box: nil, candidates: nil, entity: "percentage",
                       value: "\(UITestMockSkontoData.percentage)", name: "skontoPercentageDiscounted"),
            Extraction(box: nil, candidates: nil, entity: "amount",
                       value: UITestMockSkontoData.skontoAmountToPay, name: "skontoAmountToPay"),
            Extraction(box: nil, candidates: nil, entity: "amount",
                       value: UITestMockSkontoData.skontoAmountDiscounted, name: "skontoAmountDiscounted"),
            Extraction(box: nil, candidates: nil, entity: "date",
                       value: skontoDueDate(daysFromToday: remainingDays), name: "skontoDueDate"),
            Extraction(box: nil, candidates: nil, entity: "numeric",
                       value: "\(remainingDays)", name: "skontoRemainingDays"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: paymentMethod, name: "skontoPaymentMethod")
        ]
        return ExtractionResult(extractions: extractions,
                                lineItems: lineItems,
                                skontoDiscounts: [skontoDiscount],
                                candidates: [:])
    }

    /**
     One line item with quantity 1, in the shape `DigitalInvoice.LineItem` parses.
     */
    private static func lineItem(description: String, price: String) -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text", value: description, name: "description"),
            Extraction(box: nil, candidates: nil, entity: "numeric", value: "1", name: "quantity"),
            Extraction(box: nil, candidates: nil, entity: "amount", value: price, name: "baseGross")
        ]
    }

    /**
     Formats today + `daysFromToday` as `yyyy-MM-dd` in the Europe/Berlin time zone.
     */
    private static func skontoDueDate(daysFromToday: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        let berlin = TimeZone(identifier: "Europe/Berlin") ?? .current
        calendar.timeZone = berlin
        let today = calendar.startOfDay(for: Date())
        let dueDate = calendar.date(byAdding: .day, value: daysFromToday, to: today) ?? today
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = berlin
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: dueDate)
    }

    // MARK: - Fraud scenario fixtures

    /**
     Shapes of fraud fixtures the mock can serve. Each shape selects a specific
     combination of `fraudSignals`, candidate IBANs, and compound extractions
     (line items, Skonto). Centralised so the `UITestMockScenario` cases stay
     declarative and the content assertions in the fraud tests reference the
     canonical values in `UITestFraudFixture`.
     */
    enum FraudScenarioShape {
        case qrPrinted
        case countryOnly
        case combined
        case qrWithoutPrinted
        case unknownSignalCode
        case missingSignals
        case qrPrintedWithSkonto
        case qrPrintedWithReturnAssistant
        case severalPrinted
    }

    /**
     Builds a fraud `ExtractionResult` for the given shape. The values come from
     `UITestFraudFixture`, so test assertions and fixtures stay in sync.
     Uses the `#if DEBUG` convenience init on `ExtractionResult` to attach
     `fraudSignals` from the example app.
     - Parameters:
       - scenario: The fraud fixture shape to build.
     - Returns: The canned extraction result ready for the SDK's fraud pipeline.
     */
    static func fraudExtractionResult(scenario: FraudScenarioShape) -> ExtractionResult {
        let qr = UITestFraudFixture.qrIBAN
        let printed = UITestFraudFixture.printedIBAN
        let sender = UITestFraudFixture.paymentRecipient
        let country = UITestFraudFixture.senderCountry

        let printedIBANs: [String]
        switch scenario {
        case .severalPrinted:
            printedIBANs = [printed] + UITestFraudFixture.additionalPrintedIBANs
        default:
            printedIBANs = [printed]
        }

        var extractions = fraudBaseExtractions(primaryIBAN: printed,
                                               paymentRecipient: sender)
        var candidates: [String: [Extraction.Candidate]] = [
            "ibans": printedIBANs.map { Extraction.Candidate(box: nil, entity: "iban", value: $0) }
        ]

        let fraudSignals: [[Extraction]]?
        var lineItems: [[Extraction]]?
        var skontoDiscounts: [[Extraction]]?

        switch scenario {
        case .qrPrinted:
            fraudSignals = [qrPrintedSignal(qrIBAN: qr)]
        case .countryOnly:
            /// Country-only variant has a single IBAN on the document — the
            /// flagged IBAN and the primary extraction `iban` must match, so
            /// feedback carries the same IBAN the warning displayed.
            extractions = fraudBaseExtractions(primaryIBAN: qr,
                                               paymentRecipient: sender)
            fraudSignals = [countrySignal(iban: qr, creditorCountry: country)]
        case .combined:
            fraudSignals = [qrPrintedSignal(qrIBAN: qr),
                            countrySignal(iban: qr, creditorCountry: country)]
        case .qrWithoutPrinted:
            /// QR signal present but no second printed candidate — resolver
            /// suppresses. Candidates must contain only the QR IBAN so
            /// `firstPrintedIBAN(excluding: qr)` returns nil; otherwise the
            /// default `[printed]` candidate list would still produce a warning.
            extractions = fraudBaseExtractions(primaryIBAN: qr,
                                               paymentRecipient: sender)
            candidates = [
                "ibans": [Extraction.Candidate(box: nil, entity: "iban", value: qr)]
            ]
            fraudSignals = [qrPrintedSignal(qrIBAN: qr)]
        case .unknownSignalCode:
            fraudSignals = [unknownSignal(iban: qr)]
        case .missingSignals:
            fraudSignals = nil
        case .qrPrintedWithSkonto:
            fraudSignals = [qrPrintedSignal(qrIBAN: qr)]
            skontoDiscounts = [skontoDiscountGroup()]
        case .qrPrintedWithReturnAssistant:
            fraudSignals = [qrPrintedSignal(qrIBAN: qr)]
            lineItems = [returnAssistantLineItem()]
        case .severalPrinted:
            fraudSignals = [qrPrintedSignal(qrIBAN: qr)]
        }

        return ExtractionResult(extractions: extractions,
                                lineItems: lineItems,
                                skontoDiscounts: skontoDiscounts,
                                crossBorderPayment: nil,
                                candidates: candidates,
                                fraudSignals: fraudSignals)
    }

    /**
     Baseline extractions used across every fraud scenario.

     Includes `paymentState = "tobepaid"` because the SDK's routing in
     `presentNextScreen(...)` only runs the fraud warning gate when
     `documentPaymentStatus == .toBePaid`. Without this marker the
     `.none` branch skips the gate and routes directly to the feature flow
     or transaction docs, so no fraud warning would appear.
     */
    private static func fraudBaseExtractions(primaryIBAN: String,
                                             paymentRecipient: String) -> [Extraction] {
        [
            Extraction(box: nil,
                       candidates: "ibans",
                       entity: "iban",
                       value: primaryIBAN,
                       name: "iban"),
            Extraction(box: nil,
                       candidates: nil,
                       entity: "text",
                       value: paymentRecipient,
                       name: "paymentRecipient"),
            Extraction(box: nil,
                       candidates: nil,
                       entity: "text",
                       value: UITestFraudFixture.paymentPurpose,
                       name: "paymentPurpose"),
            Extraction(box: nil,
                       candidates: "amounts",
                       entity: "amount",
                       value: UITestFraudFixture.amount,
                       name: "amountToPay"),
            Extraction(box: nil,
                       candidates: nil,
                       entity: "text",
                       value: "tobepaid",
                       name: "paymentState")
        ]
    }

    /** Builds a `QR_PRINTED_IBAN_MISMATCH` fraud signal group. */
    private static func qrPrintedSignal(qrIBAN: String) -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "QR_PRINTED_IBAN_MISMATCH", name: "signalCode"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "CHECK", name: "severity"),
            Extraction(box: nil, candidates: nil, entity: "iban",
                       value: qrIBAN, name: "iban")
        ]
    }

    /** Builds an `IBAN_COUNTRY_MISMATCH` fraud signal group. */
    private static func countrySignal(iban: String,
                                      creditorCountry: String) -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "IBAN_COUNTRY_MISMATCH", name: "signalCode"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "CHECK", name: "severity"),
            Extraction(box: nil, candidates: nil, entity: "iban",
                       value: iban, name: "iban"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: creditorCountry, name: "creditorCountry")
        ]
    }

    /**
     Builds a fraud signal group with an unknown `signalCode` string — the
     mapper must drop it, so the fraud warning stays suppressed.
     */
    private static func unknownSignal(iban: String) -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "FUTURE_UNKNOWN_SIGNAL", name: "signalCode"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "CHECK", name: "severity"),
            Extraction(box: nil, candidates: nil, entity: "iban",
                       value: iban, name: "iban")
        ]
    }

    /**
     Minimal Skonto discount group — all six fields `SkontoDiscountDetails.init`
     requires. Missing one makes the SDK silently skip the Skonto screen.
     */
    private static func skontoDiscountGroup() -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "cash", name: "skontoPaymentMethod"),
            Extraction(box: nil, candidates: nil, entity: "amount",
                       value: UITestFraudFixture.amount, name: "skontoAmountToPayCalculated"),
            Extraction(box: nil, candidates: nil, entity: "amount",
                       value: "1.26:EUR", name: "skontoAmountDiscountedCalculated"),
            Extraction(box: nil, candidates: nil, entity: "date",
                       value: "2099-12-31", name: "skontoDueDateCalculated"),
            Extraction(box: nil, candidates: nil, entity: "percentage",
                       value: "3.00", name: "skontoPercentageDiscountedCalculated"),
            Extraction(box: nil, candidates: nil, entity: "number",
                       value: "30", name: "skontoRemainingDays")
        ]
    }

    /** Minimal Return Assistant line item so the RA screen renders. */
    private static func returnAssistantLineItem() -> [Extraction] {
        [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "Fraud mock line item", name: "description"),
            Extraction(box: nil, candidates: nil, entity: "amount",
                       value: UITestFraudFixture.amount, name: "baseGross"),
            Extraction(box: nil, candidates: nil, entity: "number",
                       value: "1", name: "quantity")
        ]
    }
}

// MARK: - GiniCaptureNetworkService

extension UITestMockBackend: GiniCaptureNetworkService {

    func upload(document: GiniCaptureDocument,
                metadata: Document.Metadata?,
                completion: @escaping UploadDocumentCompletion) {
        print("🧪 UI test mock backend - upload")
        completion(.success(mockDocument))
    }

    func analyse(partialDocuments: [PartialDocumentInfo],
                 metadata: Document.Metadata?,
                 cancellationToken: CancellationToken,
                 completion: @escaping (Result<(document: Document, extractionResult: ExtractionResult), GiniError>) -> Void) {
        print("🧪 UI test mock backend - analyse (scenario: \(scenario.rawValue), delay: \(analysisDelay)s)")
        let deliver = { [scenario, mockDocument] in
            switch scenario.analysisOutcome {
            case .success(let extractionResult):
                completion(.success((document: mockDocument, extractionResult: extractionResult)))
            case .failure(let error):
                completion(.failure(error))
            }
        }
        if analysisDelay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + analysisDelay, execute: deliver)
        } else {
            deliver()
        }
    }

    func delete(document: Document,
                completion: @escaping (Result<String, GiniError>) -> Void) {
        print("🧪 UI test mock backend - delete")
        completion(.success(document.id))
    }

    func cleanup() {
        print("🧪 UI test mock backend - cleanup")
    }

    func sendFeedback(document: Document,
                      updatedExtractions: [Extraction],
                      updatedCompoundExtractions: [String: [[Extraction]]]?,
                      completion: @escaping (Result<Void, GiniError>) -> Void) {
        print("🧪 UI test mock backend - send feedback (document)")
        /// Persist the captured feedback via a 1×1 marker UIView per extraction
        /// so XCUITest can query it without reflection — the accessibilityIdentifier
        /// carries the name=value pair that the SDK sent back for IBAN/BIC
        /// retention assertions in FraudFeedbackTests.
        UITestFeedbackCapture.record(extractions: updatedExtractions,
                                     compound: updatedCompoundExtractions)
        completion(.success(()))
    }

    /**
     The SDK's modern feedback call path uses `sendFeedback(documentId:...)` —
     the protocol's default implementation for that overload is empty, so the
     mock must override it or every feedback payload is silently dropped
     before `UITestFeedbackCapture` ever sees it.
     */
    func sendFeedback(documentId: String,
                      updatedExtractions: [Extraction],
                      updatedCompoundExtractions: [String: [[Extraction]]]?,
                      completion: @escaping (Result<Void, GiniError>) -> Void) {
        print("🧪 UI test mock backend - send feedback (documentId)")
        UITestFeedbackCapture.record(extractions: updatedExtractions,
                                     compound: updatedCompoundExtractions)
        completion(.success(()))
    }

    func log(errorEvent: ErrorEvent,
             completion: @escaping (Result<Void, GiniError>) -> Void) {
        print("🧪 UI test mock backend - log error event")
        completion(.success(()))
    }
}

// MARK: - UI-test helpers (custom loading indicator + delegate observers)

/**
 UI-test stand-in for `CustomLoadingIndicatorAdapter`. Attached when
 `-UITestInjectCustomLoadingIndicator` is passed so tests can prove the branded Gini
 indicator wins over an integrator-provided one when the flag is on.
 */
final class UITestCustomLoadingIndicator: UIView, CustomLoadingIndicatorAdapter {

    /**
     Stable identifier XCUITest queries via `app.otherElements[…]`.
     */
    static let accessibilityID = "analysis.customLoadingIndicator"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        accessibilityIdentifier = Self.accessibilityID
        isAccessibilityElement = true
        accessibilityLabel = "UI test custom loading indicator"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Non-zero intrinsic size — XCUITest skips zero-sized `.other` elements from its accessibility snapshot.
    override var intrinsicContentSize: CGSize {
        CGSize(width: 44, height: 44)
    }

    func startAnimation() {}
    func stopAnimation() {}

    func injectedView() -> UIView { self }
    func onDeinit() {}
}

/**
 UI-test bridge for observing SDK delegate callbacks. `install()` arms the bridge;
 firings attach a fresh 1x1 marker view to the key window so XCUITest can resolve the
 transition via `waitForExistence(timeout:)`.
 */
enum UITestDelegateObservers {

    static let didCancelCapturingIdentifier = "uitest.observer.didCancelCapturing"
    static let giniCaptureAnalysisDidFinishIdentifier = "uitest.observer.giniCaptureAnalysisDidFinishWith"

    private static var armed = false

    static func install() {
        armed = true
    }

    static func recordDidCancelCapturing() {
        guard armed else { return }
        DispatchQueue.main.async {
            attachMarkerIfNeeded(identifier: didCancelCapturingIdentifier)
        }
    }

    static func recordGiniCaptureAnalysisDidFinish() {
        guard armed else { return }
        DispatchQueue.main.async {
            attachMarkerIfNeeded(identifier: giniCaptureAnalysisDidFinishIdentifier)
        }
    }

    private static func attachMarkerIfNeeded(identifier: String) {
        guard let window = Self.keyWindow() else { return }
        let alreadyThere = window.subviews.contains {
            $0.accessibilityIdentifier == identifier
        }
        guard !alreadyThere else { return }
        let marker = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        marker.backgroundColor = .clear
        marker.accessibilityIdentifier = identifier
        marker.isAccessibilityElement = true
        window.addSubview(marker)
    }

    private static func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }
}

// MARK: - ClientConfigurationServiceProtocol

extension UITestMockBackend: ClientConfigurationServiceProtocol {

    func fetchConfigurations(completion: @escaping CompletionResult<ClientConfiguration>) {
        print("🧪 UI test mock backend - client configuration (overrides: \(clientConfigurationOverrides))")
        let configuration = ClientConfiguration(clientID: "ui-test-mock",
                                                userJourneyAnalyticsEnabled: flag("userJourneyAnalyticsEnabled"),
                                                skontoEnabled: flag("skontoEnabled"),
                                                returnAssistantEnabled: flag("returnAssistantEnabled"),
                                                transactionDocsEnabled: flag("transactionDocsEnabled"),
                                                instantPaymentEnabled: flag("instantPaymentEnabled"),
                                                qrCodeEducationEnabled: flag("qrCodeEducationEnabled"),
                                                eInvoiceEnabled: flag("eInvoiceEnabled"),
                                                savePhotosLocallyEnabled: flag("savePhotosLocallyEnabled"),
                                                alreadyPaidHintEnabled: flag("alreadyPaidHintEnabled"),
                                                paymentDueHintEnabled: flag("paymentDueHintEnabled"),
                                                creditNoteHintEnabled: flag("creditNoteHintEnabled"),
                                                paymentScheduleHintEnabled: flag("paymentScheduleHintEnabled"),
                                                unsupportedQRCodeWarningEnabled: flag("unsupportedQRCodeWarningEnabled"),
                                                ingredientBrandScreens: ingredientBrandScreens,
                                                weroQRCodeScanningEnabled: flag("weroQRCodeScanningEnabled"),
                                                fraudSignalsEnabled: flag("fraudSignalsEnabled"))
        completion(.success(configuration))
    }
}

/**
 UI-test bridge for the extractions the SDK sends via `sendFeedback(...)`.
 `record(...)` attaches a 1×1 marker view per named extraction;
 its `accessibilityIdentifier` is `"uitest.feedback.<name>=<value>"` — tests query by prefix.
 */
enum UITestFeedbackCapture {

    /** Common prefix for every feedback marker identifier. */
    static let identifierPrefix = "uitest.feedback."

    /**
     Records one marker per extraction in `updatedExtractions`. Compound
     extraction groups (line items, Skonto, fraudSignals) are flattened to
     `<groupKey>.<name>=<value>` so BIC-retention assertions can match
     `iban=…` / `bic=…` without caring whether they were top-level or
     grouped.
     */
    static func record(extractions: [Extraction],
                       compound: [String: [[Extraction]]]?) {
        DispatchQueue.main.async {
            for extraction in extractions {
                attach(extraction: extraction, prefix: "")
            }
            guard let compound else { return }
            for (groupKey, groups) in compound {
                for group in groups {
                    for extraction in group {
                        attach(extraction: extraction, prefix: "\(groupKey).")
                    }
                }
            }
        }
    }

    private static func attach(extraction: Extraction, prefix: String) {
        guard let window = keyWindow(),
              let name = extraction.name else { return }
        let id = "\(identifierPrefix)\(prefix)\(name)=\(extraction.value)"
        let marker = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        marker.backgroundColor = .clear
        marker.accessibilityIdentifier = id
        marker.isAccessibilityElement = true
        window.addSubview(marker)
    }

    private static func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }
}

#endif
