//
//  UITestMockBackend.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import UIKit
import GiniBankAPILibrary
import GiniCaptureSDK

// Test scaffolding must never ship in the production binary; UI test runs
// (locally and on BrowserStack) always build the Debug configuration.
#if DEBUG

/**
 UI-test-only mock backend replacing the Gini API for deterministic UI tests.

 Manual test cases that rewrite backend responses with Charles cannot run on
 BrowserStack (no proxy on real devices). This class replaces the network layer
 through the SDK's public custom-networking entry point instead: it serves a canned
 analysis outcome selected by scenario name, and a `ClientConfiguration` assembled
 from generic flag overrides — any backend flag combination without new code.

 Activation — pass launch arguments from a UI test:

     app.launchArguments += ["-UITestMockScenario", "creditNote",
                             "-UITestMockClientConfig", "creditNoteHintEnabled=true"]

 `ScreenAPICoordinator` picks it up via `fromLaunchArguments()`. Never active in
 normal app runs. Unknown scenario names or flag keys fail loudly with
 `preconditionFailure` — a typo must fail loudly in every build configuration
 and never silently test the wrong behaviour.

 Extending: add a case to `UITestMockScenario` with its payload (or error).
 The client configuration needs no extension — every flag is overridable via
 `-UITestMockClientConfig "flagA=true,flagB=false"`; unlisted flags default to false.

 Limits: `layout`/`pages`/`documentPage` keep the protocol's no-op defaults, so
 flows that await a document preview (TransactionDocs preview) are not supported —
 keep `transactionDocsEnabled` overridden to false or extend those methods first.
 The real pipeline (auth, upload mechanics) is bypassed; keep real-backend smoke
 tests alongside mock-based ones.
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
        }
    }
}

/**
 Amounts served by the `skontoReturnAssistant*` mock scenarios. The UI tests assert
 against the same numbers (`UITestMockSkontoData` is mirrored in the UI test target).
 */
enum UITestMockSkontoData {

    /**
     Gross price of the first line item, `"30.00:EUR"`.
     */
    static let lineItem1Price = "30.00:EUR"

    /**
     Gross price of the second line item, `"12.00:EUR"`.
     */
    static let lineItem2Price = "12.00:EUR"

    /**
     Invoice total (`amountToPay`), the sum of both line items.
     */
    static let amountToPay = "42.00:EUR"

    /**
     Skonto percentage.
     */
    static let percentage = "3"

    /**
     Amount to pay with Skonto: 42.00 − 3 %.
     */
    static let skontoAmountToPay = "40.74:EUR"

    /**
     Amount saved with Skonto.
     */
    static let skontoAmountDiscounted = "1.26:EUR"

    /**
     Remaining days of the cash-only (not today) scenario.
     */
    static let cashOnlyRemainingDays = 14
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
        "weroQRCodeScanningEnabled"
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
                       value: UITestMockSkontoData.percentage, name: "skontoPercentageDiscounted"),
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
        print("🧪 UI test mock backend - send feedback")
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

#endif
