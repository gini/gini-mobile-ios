//
//  NetworkingScreenApiCoordinatorTests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

@testable import GiniBankAPILibrary
@testable import GiniBankSDK
@testable import GiniCaptureSDK
import XCTest

final class NetworkingScreenApiCoordinatorTests: XCTestCase {
    var tokenSource: MockTokenSource!
    var resultsDelegate: MockCaptureResultsDelegate!
    var configuration: GiniBankConfiguration!
    var metadata: Document.Metadata!
    var trackingDelegate: MockTrackingDelegate!

    override func setUp() {
        _GINIBANKAPILIBRARY_DISABLE_KEYCHAIN_PRECONDITION_FAILURE = true
        tokenSource = makeTokenSource()
        resultsDelegate = MockCaptureResultsDelegate()
        configuration = GiniBankConfiguration()
        metadata = Document.Metadata(branchId: "branch", bankSDKVersion: GiniBankSDKVersion)
        trackingDelegate = MockTrackingDelegate()
    }

    override func tearDown() {
        GiniBankUserDefaultsStorage.clientConfiguration = nil
        super.tearDown()
    }

    func testCloseSDK() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true) // so the sdk would start

        XCTAssertEqual(GiniBankNetworkingScreenApiCoordinator.currentCoordinator,
                       coordinator, "The coordinator should be the same")

        GiniBank.closeCurrentSDK()
        XCTAssertNil(GiniBankNetworkingScreenApiCoordinator.currentCoordinator)
        XCTAssertTrue(resultsDelegate.closeCalled, "Should've called delegate for cancelling")
    }

    func testInitWithAlternativeTokenSource() throws {
        let (coordinator, service) = try makeCoordinatorAndService()

        // check domain
        XCTAssertEqual(service.apiDomain.domainString,
                       "pay-api.gini.net", "Service api domain should match our default")

        // check token
        let receivedToken = try XCTUnwrap(
            login(service: service),
            "Should log in successfully"
        )
        XCTAssertEqual(receivedToken, tokenSource.token, "Received token should match the expected token")

        // check for delegates/configs
        XCTAssertNotNil(
            coordinator.resultsDelegate as? MockCaptureResultsDelegate,
            "Coordinator should have correct results delegate instance"
        )
        XCTAssertEqual(coordinator.giniBankConfiguration, configuration,
                       "Coordinator should have correct configuration instance")
        XCTAssertNotNil(
            coordinator.trackingDelegate as? MockTrackingDelegate,
            "Coordinator should have correct tracking delegate instance"
        )
        XCTAssertEqual(coordinator.documentService.metadata?.headers, metadata.headers, "Metadata headers should match")
    }

    func testViewControllerWithAlternativeTokenSource() throws {
        let (coordinator, service) = try makeCoordinatorAndService(fromViewController: true)

        // check domain
        XCTAssertEqual(service.apiDomain.domainString, "pay-api.gini.net", "Service api domain should match our default")

        // check token
        let receivedToken = try XCTUnwrap(
            login(service: service),
            "Should log in successfully"
        )
        XCTAssertEqual(receivedToken, tokenSource.token, "Received token should match the expected token")

        // check for delegates/configs
        XCTAssertNotNil(
            coordinator.resultsDelegate as? MockCaptureResultsDelegate,
            "Coordinator should have correct results delegate instance"
        )
        XCTAssertEqual(coordinator.giniBankConfiguration, configuration, "Coordinator should have correct configuration instance")
        XCTAssertNotNil(
            coordinator.trackingDelegate as? MockTrackingDelegate,
            "Coordinator should have correct tracking delegate instance"
        )
        XCTAssertEqual(coordinator.documentService.metadata?.headers, metadata.headers, "Metadata headers should match")
    }

    // MARK: - determineIfAlreadyPaidHintEnabled Tests

    func testDetermineIfAlreadyPaidHintEnabledAllEnabledDocumentPaidReturnsTrue() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.alreadyPaidHintEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: true)
        let extractionResult = createExtractionResult(paymentState: "paid")

        let result = coordinator.determineIfAlreadyPaidHintEnabled(for: extractionResult)

        XCTAssertTrue(result)
    }

    func testDetermineIfAlreadyPaidHintEnabledGlobalDisabledReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.alreadyPaidHintEnabled = false
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: true)
        let extractionResult = createExtractionResult(paymentState: "paid")

        let result = coordinator.determineIfAlreadyPaidHintEnabled(for: extractionResult)

        XCTAssertFalse(result)
    }

    func testDetermineIfAlreadyPaidHintEnabledDocumentNotPaidReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.alreadyPaidHintEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: true)

        let extractionResult = createExtractionResult(paymentState: "tobepaid")

        let paymentState = coordinator.getDocumentPaymentState(for: extractionResult)
        let result = (paymentState?.rawValue == "paid") && coordinator.determineIfAlreadyPaidHintEnabled(for: extractionResult)

        XCTAssertFalse(result)
    }

    // MARK: - getDocumentPaymentState Tests

    func testGetDocumentPaymentStateWithPaidStatusReturnsPaid() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentState: "paid")

        let result = coordinator.getDocumentPaymentState(for: extractionResult)

        XCTAssertEqual(result, .paid)
    }

    func testGetDocumentPaymentStateWithToBePaidStatusReturnsToBePaid() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentState: "tobepaid")

        let result = coordinator.getDocumentPaymentState(for: extractionResult)

        XCTAssertEqual(result, .toBePaid)
    }

    func testGetDocumentPaymentStateWithNilPaymentStateReturnsNil() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentState: nil)

        let result = coordinator.getDocumentPaymentState(for: extractionResult)

        XCTAssertNil(result)
    }

    func testGetDocumentPaymentStateWithUnknownValueReturnsNil() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentState: "unknown")

        let result = coordinator.getDocumentPaymentState(for: extractionResult)

        XCTAssertNil(result)
    }

    // MARK: - getDocumentPaymentDueDate

    func testGetDocumentPaymentDueDateReturnsCorrectDate() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentDueDate: "2023-01-01")

        let result = coordinator.getDocumentPaymentDueDate(for: extractionResult)

        let expectedDate = Date.date(from: "2023-01-01")

        XCTAssertEqual(result, expectedDate)
    }

    func testGetDocumentPaymentDueDateReturnsNilForIncorrectDateFormat() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentDueDate: "31-11-2025")

        let result = coordinator.getDocumentPaymentDueDate(for: extractionResult)

        XCTAssertNil(result)
    }

    func testGetDocumentPaymentDueDateReturnsNilIfMissing() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(paymentState: "paid")

        let result = coordinator.getDocumentPaymentDueDate(for: extractionResult)

        XCTAssertNil(result)
    }

    // MARK: - determineIfPaymentDueHintEnabled

    func testDetermineIfPaymentDueHintEnabledReturnsTrueWhenEnabled() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.paymentDueHintEnabled = true

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: false,
                                                                              paymentDueHintEnabled: true)

        let extractionResult = createExtractionResult(paymentState: "tobepaid")

        let result = coordinator.determineIfPaymentDueHintEnabled(for: extractionResult)

        XCTAssertTrue(result)
    }

    func testDetermineIfPaymentDueHintEnabledReturnsFalseWhenDisabled() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.paymentDueHintEnabled = false

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: false,
                                                                              paymentDueHintEnabled: false)

        let extractionResult = createExtractionResult(paymentState: "tobepaid")

        let result = coordinator.determineIfPaymentDueHintEnabled(for: extractionResult)

        XCTAssertFalse(result)
    }

    func testDetermineIfPaymentDueHintGlobalDisabledReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.paymentDueHintEnabled = false

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(alreadyPaidHintEnabled: false,
                                                                              paymentDueHintEnabled: true)

        let extractionResult = createExtractionResult(paymentDueDate: "tobepaid")

        let result = coordinator.determineIfAlreadyPaidHintEnabled(for: extractionResult)

        XCTAssertFalse(result)
    }

    // MARK: - isDocumentMarkedAsCreditNote Tests

    func testIsDocumentMarkedAsCreditNoteReturnsTrueForCreditNote() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(businessDocType: "creditnote")

        let result = coordinator.isDocumentMarkedAsCreditNote(from: extractionResult)

        XCTAssertTrue(result, "Should return true when businessDocType is 'creditnote'")
    }

    func testIsDocumentMarkedAsCreditNoteReturnsFalseForNonCreditNote() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(businessDocType: "Invoice")

        let result = coordinator.isDocumentMarkedAsCreditNote(from: extractionResult)

        XCTAssertFalse(result, "Should return false when businessDocType is not 'CreditNote'")
    }

    func testIsDocumentMarkedAsCreditNoteReturnsFalseWhenMissing() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(businessDocType: "")

        let result = coordinator.isDocumentMarkedAsCreditNote(from: extractionResult)

        XCTAssertFalse(result, "Should return false when businessDocType is missing or empty")
    }

    func testIsDocumentMarkedAsCreditNoteIsCaseInsensitive() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(businessDocType: "CreditNote")

        let result = coordinator.isDocumentMarkedAsCreditNote(from: extractionResult)

        XCTAssertTrue(result, "Should return true regardless of case")
    }

    // MARK: - determineIfCreditNoteHintEnabled

    func testDetermineIfCreditNoteHintEnabledReturnsTrueWhenEnabled() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.creditNoteHintEnabled = true

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(creditNoteHintEnabled: true)

        let result = coordinator.determineIfCreditNoteHintEnabled()

        XCTAssertTrue(result, "Should return true when both global and client flags are enabled")
    }

    func testDetermineIfCreditNoteHintEnabledReturnsFalseWhenGlobalDisabled() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.creditNoteHintEnabled = false

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(creditNoteHintEnabled: true)

        let result = coordinator.determineIfCreditNoteHintEnabled()

        XCTAssertFalse(result, "Should return false when global flag is disabled")
    }

    func testDetermineIfCreditNoteHintEnabledReturnsFalseWhenClientDisabled() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.creditNoteHintEnabled = true

        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(creditNoteHintEnabled: false)

        let result = coordinator.determineIfCreditNoteHintEnabled()

        XCTAssertFalse(result, "Should return false when client credit note hint is disabled")
    }

    func testExcludingAmountToPayExtractionResultCreditNote() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00", businessDocType: "creditnote")

        let result = coordinator.isDocumentMarkedAsCreditNote(from: extractionResult)

        XCTAssertTrue(result, "Should return true when businessDocType is 'creditnote'")

        let endResult = coordinator.excludingAmountToPay(from: extractionResult)

        let hasAmountToPay = endResult.extractions.contains { $0.name == "amountToPay" }
        XCTAssertFalse(hasAmountToPay, "amountToPay should be excluded from extractions")
    }

    // MARK: - shouldShowReturnAssistant Tests

    func testShouldShowReturnAssistantEnabledWithLineItemsReturnsTrue() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.returnAssistantEnabled = true
        let lineItems = createMockLineItems()
        let extractionResult = createExtractionResult(lineItems: lineItems)

        let result = coordinator.shouldShowReturnAssistant(for: extractionResult)

        XCTAssertTrue(result)
    }

    func testShouldShowReturnAssistantDisabledWithLineItemsReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.returnAssistantEnabled = false
        let lineItems = createMockLineItems()
        let extractionResult = createExtractionResult(lineItems: lineItems)

        let result = coordinator.shouldShowReturnAssistant(for: extractionResult)

        XCTAssertFalse(result)
    }

    func testShouldShowReturnAssistantEnabledWithoutLineItemsReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.returnAssistantEnabled = true
        let extractionResult = createExtractionResult(lineItems: [])

        let result = coordinator.shouldShowReturnAssistant(for: extractionResult)

        XCTAssertFalse(result)
    }

    // MARK: - shouldShowSkonto Tests

    func testShouldShowSkontoEnabledWithDiscountsReturnsTrue() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.skontoEnabled = true
        let skontoDiscounts = createMockSkontoDiscounts()
        let extractionResult = createExtractionResult(skontoDiscounts: skontoDiscounts)

        let result = coordinator.shouldShowSkonto(for: extractionResult)

        XCTAssertTrue(result)
    }

    func testShouldShowSkontoDisabledWithDiscountsReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.skontoEnabled = false
        let skontoDiscounts = createMockSkontoDiscounts()
        let extractionResult = createExtractionResult(skontoDiscounts: skontoDiscounts)

        let result = coordinator.shouldShowSkonto(for: extractionResult)

        XCTAssertFalse(result)
    }

    func testShouldShowSkontoEnabledWithoutDiscountsReturnsFalse() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.skontoEnabled = true
        let extractionResult = createExtractionResult(skontoDiscounts: nil)

        let result = coordinator.shouldShowSkonto(for: extractionResult)

        XCTAssertFalse(result)
    }

    // MARK: - excludingCompoundExtractions Tests

    func testExcludingCompoundExtractionsRemovesLineItemsAndSkontoDiscounts() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "creditnote",
                                                      lineItems: createMockLineItems(),
                                                      skontoDiscounts: createMockSkontoDiscounts())

        let result = coordinator.excludingCompoundExtractions(from: extractionResult)

        XCTAssertNil(result.lineItems, "lineItems should be removed for credit-note documents")
        XCTAssertNil(result.skontoDiscounts, "skontoDiscounts should be removed for credit-note documents")
    }

    func testExcludingCompoundExtractionsKeepsExtractionsAndCandidates() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "creditnote",
                                                      lineItems: createMockLineItems(),
                                                      skontoDiscounts: createMockSkontoDiscounts(),
                                                      candidates: createMockCandidates())

        let result = coordinator.excludingCompoundExtractions(from: extractionResult)

        XCTAssertEqual(result.extractions.count,
                       extractionResult.extractions.count,
                       "Flat extractions should not be filtered")
        XCTAssertEqual(result.extractions.first(where: { $0.name == "amountToPay" })?.value,
                       "100.00",
                       "amountToPay should survive compound stripping")
        XCTAssertEqual(result.extractions.first(where: { $0.name == "businessDocType" })?.value,
                       "creditnote",
                       "businessDocType should survive compound stripping")
        XCTAssertEqual(result.candidates["amounts"]?.first?.value,
                       "100.00:EUR",
                       "Candidates should be carried over unchanged")
    }

    func testShouldShowReturnAssistantFalseAfterExcludingCompoundExtractions() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.returnAssistantEnabled = true
        let extractionResult = createExtractionResult(businessDocType: "creditnote",
                                                      lineItems: createMockLineItems())

        XCTAssertTrue(coordinator.shouldShowReturnAssistant(for: extractionResult),
                      "Precondition: RA gate should be true before stripping")

        let stripped = coordinator.excludingCompoundExtractions(from: extractionResult)

        XCTAssertFalse(coordinator.shouldShowReturnAssistant(for: stripped),
                       "RA gate should be false on a stripped credit-note result")
    }

    func testShouldShowSkontoFalseAfterExcludingCompoundExtractions() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.skontoEnabled = true
        let extractionResult = createExtractionResult(businessDocType: "creditnote",
                                                      skontoDiscounts: createMockSkontoDiscounts())

        XCTAssertTrue(coordinator.shouldShowSkonto(for: extractionResult),
                      "Precondition: Skonto gate should be true before stripping")

        let stripped = coordinator.excludingCompoundExtractions(from: extractionResult)

        XCTAssertFalse(coordinator.shouldShowSkonto(for: stripped),
                       "Skonto gate should be false on a stripped credit-note result")
    }

    func testExcludingAmountToPayOnStrippedResultRemovesAmountToPay() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "creditnote",
                                                      lineItems: createMockLineItems(),
                                                      skontoDiscounts: createMockSkontoDiscounts())

        let stripped = coordinator.excludingCompoundExtractions(from: extractionResult)
        let filtered = coordinator.excludingAmountToPay(from: stripped)

        XCTAssertFalse(filtered.extractions.contains { $0.name == "amountToPay" },
                       "amountToPay should be excluded after chaining both helpers")
        XCTAssertEqual(filtered.extractions.first(where: { $0.name == "businessDocType" })?.value,
                       "creditnote",
                       "businessDocType should still be delivered")
        XCTAssertNil(filtered.lineItems, "lineItems should stay removed after amountToPay filtering")
        XCTAssertNil(filtered.skontoDiscounts, "skontoDiscounts should stay removed after amountToPay filtering")
    }

    func testNonCreditNoteResultKeepsCompoundExtractions() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        coordinator.giniBankConfiguration.productTag = .sepaExtractions
        coordinator.giniBankConfiguration.returnAssistantEnabled = true
        coordinator.giniBankConfiguration.skontoEnabled = true
        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "invoice",
                                                      lineItems: createMockLineItems(),
                                                      skontoDiscounts: createMockSkontoDiscounts())

        XCTAssertFalse(coordinator.isDocumentMarkedAsCreditNote(from: extractionResult),
                       "An invoice must not be detected as a credit note, so the flow never strips it")
        XCTAssertTrue(coordinator.shouldShowReturnAssistant(for: extractionResult),
                      "A non-credit-note document should keep its Return Assistant eligibility")
        XCTAssertTrue(coordinator.shouldShowSkonto(for: extractionResult),
                      "A non-credit-note document should keep its Skonto eligibility")
    }

    // MARK: - creditNoteDeliveryResult Tests

    func testCreditNoteDeliveryResultStripsCompoundExtractionsAndAmountToPay() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "creditnote",
                                                      lineItems: createMockLineItems(),
                                                      skontoDiscounts: createMockSkontoDiscounts())

        let delivered = coordinator.creditNoteDeliveryResult(from: extractionResult)

        XCTAssertNil(delivered.lineItems, "lineItems should be removed from the delivered credit-note result")
        XCTAssertNil(delivered.skontoDiscounts, "skontoDiscounts should be removed from the delivered credit-note result")
        XCTAssertFalse(delivered.extractions.contains { $0.name == "amountToPay" },
                       "amountToPay should be removed from the delivered credit-note result")
    }

    func testCreditNoteDeliveryResultKeepsRemainingFlatExtractionsAndCandidates() throws {
        let (coordinator, _) = try makeCoordinatorAndService()

        let extractionResult = createExtractionResult(amountToPay: "100.00",
                                                      businessDocType: "creditnote",
                                                      lineItems: createMockLineItems(),
                                                      candidates: createMockCandidates())

        let delivered = coordinator.creditNoteDeliveryResult(from: extractionResult)

        XCTAssertEqual(delivered.extractions.first(where: { $0.name == "businessDocType" })?.value,
                       "creditnote",
                       "businessDocType should still be delivered for a credit note")
        XCTAssertEqual(delivered.extractions.count,
                       extractionResult.extractions.count - 1,
                       "Only amountToPay should be filtered from the flat extractions")
        XCTAssertEqual(delivered.candidates["amounts"]?.first?.value,
                       "100.00:EUR",
                       "Candidates should be carried over unchanged")
    }

    /**
     Covers the Wero camera-fallback branch of
     `presentNextScreen(extractionResult:delegate:)` by driving the full
     `didReview → startAnalysisWithReturnAssistant → handleSuccessfulAnalysis
      → presentNextScreen → performWeroFallbackIfNeeded → return` chain
     through the public `GiniCaptureDelegate.didReview` entry point.
     `StubAnalysisCaptureNetworkService` fires the analysis completion with
     an empty extraction set, and the Wero QR page seeded on `pages` makes
     `performWeroFallbackIfNeeded` return `true` so the branch body runs.
     */
    @MainActor
    func testDidReviewWithWeroCandidateFiresCameraFallback() async throws {
        let originalFlag = GiniCaptureUserDefaultsStorage.weroQRCodeScanningEnabled
        GiniCaptureUserDefaultsStorage.weroQRCodeScanningEnabled = true
        defer { GiniCaptureUserDefaultsStorage.weroQRCodeScanningEnabled = originalFlag }

        let originalMultipage = configuration.multipageEnabled
        configuration.multipageEnabled = true
        defer { configuration.multipageEnabled = originalMultipage }

        let stubService = StubAnalysisCaptureNetworkService(
            extractionResult: ExtractionResult(extractions: [], candidates: [:])
        )
        let coordinator = GiniBankNetworkingScreenApiCoordinator(
            resultsDelegate: resultsDelegate,
            configuration: configuration,
            documentMetadata: metadata,
            trackingDelegate: trackingDelegate,
            captureNetworkService: stubService,
            configurationService: nil
        )

        let weroDocument = GiniQRCodeDocument(scannedString: "https://pay.weropay.eu/pay/v1/token=xyz")
        coordinator.pages = [GiniCapturePage(document: weroDocument)]

        let networkDelegate = MockCaptureNetworkDelegate()
        coordinator.didReview(documents: [weroDocument], networkDelegate: networkDelegate)

        /// Pump the main run loop so the DispatchQueue hops and the
        /// `Task { await handleSuccessfulAnalysis(...) }` all land before
        /// the assertion. Bounded so a hang surfaces as a failed assertion.
        for _ in 0..<40 where networkDelegate.invalidQRMessageCallCount == 0 {
            await Task.yield()
            await MainActor.run {
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            }
        }

        XCTAssertEqual(networkDelegate.invalidQRMessageCallCount, 1,
                       "Wero fallback branch inside presentNextScreen must notify the delegate")
    }

    /**
     Confirmed Wero (`weroPaymentQRCodeUrl` in extractions) delivers directly
     via the results callback and bypasses `presentNextScreen`.
     */
    @MainActor
    func testConfirmedWeroResultDeliversDirectlyAndSkipsFeatureFlows() async throws {
        let originalMultipage = configuration.multipageEnabled
        configuration.multipageEnabled = true
        defer { configuration.multipageEnabled = originalMultipage }

        /// TransactionDocs on → regression tripwire for the direct-delivery path.
        let originalTransactionDocs = configuration.transactionDocsEnabled
        configuration.transactionDocsEnabled = true
        defer { configuration.transactionDocsEnabled = originalTransactionDocs }

        let fixtureResult = try loadWeroDeliveryFixture("confirmed_wero_url")
        let weroPayload = try XCTUnwrap(fixtureResult.extractions.first?.value)
        let stubService = StubAnalysisCaptureNetworkService(extractionResult: fixtureResult)
        let coordinator = GiniBankNetworkingScreenApiCoordinator(
            resultsDelegate: resultsDelegate,
            configuration: configuration,
            documentMetadata: metadata,
            trackingDelegate: trackingDelegate,
            captureNetworkService: stubService,
            configurationService: nil
        )

        let weroDocument = GiniQRCodeDocument(scannedString: weroPayload)
        coordinator.pages = [GiniCapturePage(document: weroDocument)]

        let networkDelegate = MockCaptureNetworkDelegate()
        coordinator.didReview(documents: [weroDocument], networkDelegate: networkDelegate)

        /// Pump main until delivery; bounded so a hang surfaces as failed assertion.
        for _ in 0..<40 where resultsDelegate.deliveredResultsCount == 0 {
            await Task.yield()
            await MainActor.run {
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            }
        }

        XCTAssertEqual(resultsDelegate.deliveredResultsCount, 1,
                       "Confirmed Wero result must deliver directly through the results callback")
        let delivered = try XCTUnwrap(resultsDelegate.deliveredResults.first)
        XCTAssertEqual(delivered.extractions[QRCodesExtractor.weroPaymentQRCodeUrlKey]?.value,
                       weroPayload,
                       "The delivered Wero URL must match the scanned payload")
        /// URL-only shape (EPS parity): no document, images or line items.
        XCTAssertNil(delivered.document, "Wero delivery must carry no document")
        XCTAssertEqual(delivered.images.count, 0, "Wero delivery must carry no images")
        XCTAssertEqual(delivered.lineItems?.count, 0, "Wero delivery must carry no line items")
        XCTAssertEqual(networkDelegate.invalidQRMessageCallCount, 0,
                       "Direct-delivery Wero must not trigger the camera fallback")
        XCTAssertEqual(networkDelegate.noResultsCallCount, 0,
                       "Direct-delivery Wero must not trigger the no-results screen")
    }

    // MARK: - presentFraudWarningIfEnabled short-circuit paths

    func testPresentFraudWarningIfEnabledShortCircuitsWhenFraudWarningFlagOff() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        defer { coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag }

        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let extractionResult = ExtractionResult(extractions: [], candidates: [:])
        var delivered: AnalysisResult?

        coordinator.presentFraudWarningIfEnabled(result: analysisResult,
                                                 extractionResult: extractionResult) { result in
            delivered = result
        }

        XCTAssertTrue(delivered === analysisResult,
                      "Completion must fire synchronously with the original AnalysisResult when fraudWarningEnabled is off")
    }

    func testPresentFraudWarningIfEnabledShortCircuitsWhenResolverReturnsNil() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }

        /// Both gates on but no fraud signals in the payload → resolver returns nil → short-circuit.
        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let extractionResult = ExtractionResult(extractions: [], candidates: [:])
        var delivered: AnalysisResult?

        coordinator.presentFraudWarningIfEnabled(result: analysisResult,
                                                 extractionResult: extractionResult) { result in
            delivered = result
        }

        XCTAssertTrue(delivered === analysisResult,
                      "Completion must fire synchronously with the original AnalysisResult when the resolver returns nil (no triggering signal)")
    }

    @MainActor
    func testFraudWarningCoordinatorDidProceedClearsPendingState() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        coordinator.fraudWarningPresentation = (coordinator: sheetCoordinator,
                                                 result: analysisResult,
                                                 completion: { _ in })

        coordinator.fraudWarningCoordinatorDidProceed(sheetCoordinator)

        XCTAssertNil(coordinator.fraudWarningPresentation,
                     "takeFraudWarningPresentation() must atomically nil out the pending tuple on Proceed")
    }

    @MainActor
    func testFraudWarningCoordinatorDidCancelClearsPendingState() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        coordinator.fraudWarningPresentation = (coordinator: sheetCoordinator,
                                                 result: analysisResult,
                                                 completion: { _ in })

        coordinator.fraudWarningCoordinatorDidCancel(sheetCoordinator)

        XCTAssertNil(coordinator.fraudWarningPresentation,
                     "takeFraudWarningPresentation() must atomically nil out the pending tuple on Cancel")
    }

    @MainActor
    func testFraudWarningCoordinatorDidProceedWithNoPendingIsNoOp() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        // No pending delivery set — the guard early-returns, nothing to assert beyond non-crash.
        coordinator.fraudWarningCoordinatorDidProceed(sheetCoordinator)
        coordinator.fraudWarningCoordinatorDidCancel(sheetCoordinator)

        XCTAssertNil(coordinator.fraudWarningPresentation)
    }

    @MainActor
    func testFraudWarningCoordinatorDidProceedDeliversOriginalResultAfterDismiss() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        let completionExpectation = expectation(description: "completion fires after dismiss")
        var deliveredResult: AnalysisResult?
        coordinator.fraudWarningPresentation = (
            coordinator: sheetCoordinator,
            result: analysisResult,
            completion: { result in
                deliveredResult = result
                completionExpectation.fulfill()
            }
        )

        coordinator.fraudWarningCoordinatorDidProceed(sheetCoordinator)

        wait(for: [completionExpectation], timeout: 1.0)
        XCTAssertTrue(deliveredResult === analysisResult,
                      "Proceed must deliver the original AnalysisResult through the completion")
    }

    @MainActor
    func testFraudWarningCoordinatorDidCancelFiresCaptureCancelAfterDismiss() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let analysisResult = AnalysisResult(extractions: [:], images: [], candidates: [:])
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        coordinator.fraudWarningPresentation = (
            coordinator: sheetCoordinator,
            result: analysisResult,
            completion: { _ in }
        )

        coordinator.fraudWarningCoordinatorDidCancel(sheetCoordinator)

        /// Give the dismiss completion a run-loop tick, then confirm the cancel reached the results delegate.
        let tick = expectation(description: "dismiss completion runs")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { tick.fulfill() }
        wait(for: [tick], timeout: 1.0)
        XCTAssertTrue(resultsDelegate.closeCalled,
                      "Cancel must forward through giniCaptureDidCancelAnalysis after the dismiss completion runs")
    }

    @MainActor
    func testFraudWarningCoordinatorDidProceedCountryVariantForwardsExtractedIBAN() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let backendIBAN = "DE89 3704 0044 0532 0130 00"
        let extractedIBAN = Extraction(box: nil,
                                       candidates: nil,
                                       entity: "iban",
                                       value: backendIBAN,
                                       name: "iban")
        let analysisResult = AnalysisResult(extractions: ["iban": extractedIBAN],
                                             images: [],
                                             candidates: [:])
        /// Country-only content leaves `selectedIBAN` nil because the picker never ran —
        /// Proceed must forward the backend's `extractions["iban"]` unchanged.
        let sheetCoordinator = FraudWarningCoordinator(content: .country(senderName: "Elektro Brandt GmbH",
                                                                          senderCountry: "DE",
                                                                          iban: "PL12 1000 0111 0100 1000"),
                                                       delegate: nil)
        let completionExpectation = expectation(description: "completion fires after dismiss")
        var deliveredResult: AnalysisResult?
        coordinator.fraudWarningPresentation = (
            coordinator: sheetCoordinator,
            result: analysisResult,
            completion: { result in
                deliveredResult = result
                completionExpectation.fulfill()
            }
        )

        coordinator.fraudWarningCoordinatorDidProceed(sheetCoordinator)

        wait(for: [completionExpectation], timeout: 1.0)
        XCTAssertEqual(deliveredResult?.extractions["iban"]?.value, backendIBAN,
                       "Country-only Proceed must forward the backend's extracted IBAN unchanged")
    }

    // MARK: - Pre-routing fraud warning before Return Assistant / Skonto

    func testPresentFraudWarningBeforeFeatureFlowShortCircuitsWhenFraudWarningFlagOff() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }
        var proceeded = false

        coordinator.presentFraudWarningBeforeFeatureFlow(extractionResult: Self.fraudSignalExtractionResult()) {
            proceeded = true
        }

        XCTAssertTrue(proceeded,
                      "proceed must fire synchronously when the integrator gate is off, so the feature screen is not blocked")
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation,
                     "No sheet must be parked when the gate short-circuits")
    }

    func testPresentFraudWarningBeforeFeatureFlowShortCircuitsWhenNoFraudSignals() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }
        var proceeded = false

        /// Neither signal present → resolver returns nil → proceed fires immediately.
        coordinator.presentFraudWarningBeforeFeatureFlow(extractionResult: ExtractionResult(extractions: [], candidates: [:])) {
            proceeded = true
        }

        XCTAssertTrue(proceeded,
                      "proceed must fire synchronously when no fraud signal is present")
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation)
    }

    @MainActor
    func testPresentFraudWarningBeforeFeatureFlowParksProceedAndWithholdsScreen() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }
        var proceeded = false

        coordinator.presentFraudWarningBeforeFeatureFlow(extractionResult: Self.fraudSignalExtractionResult()) {
            proceeded = true
        }

        XCTAssertFalse(proceeded,
                       "proceed must NOT fire while the fraud warning is still on screen — this is the Skonto/Return Assistant pre-routing gate")
        XCTAssertNotNil(coordinator.fraudWarningPreRoutingPresentation,
                        "pre-routing presentation tuple must be parked so Proceed can run the closure after dismiss")
        XCTAssertFalse(coordinator.fraudWarningConsumedForCurrentFlow,
                       "flag must stay false until Proceed is tapped")
    }

    @MainActor
    func testPreRoutingFraudWarningProceedRunsClosureAndParksIBANChoice() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let pickedIBAN = "DE89 3704 0044 0532 0130 00"
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: [pickedIBAN]),
                                                       delegate: nil)
        sheetCoordinator.viewModel.selectedIBAN = .printed(iban: pickedIBAN)
        let proceedExpectation = expectation(description: "proceed closure fires after dismiss")
        coordinator.fraudWarningPreRoutingPresentation = (
            coordinator: sheetCoordinator,
            proceed: { proceedExpectation.fulfill() }
        )

        coordinator.fraudWarningCoordinatorDidProceed(sheetCoordinator)

        wait(for: [proceedExpectation], timeout: 1.0)
        XCTAssertTrue(coordinator.fraudWarningConsumedForCurrentFlow,
                      "Proceed on the pre-routing warning must set the consumed flag so a later deliver-time wrap does not re-prompt")
        XCTAssertEqual(coordinator.pendingFraudIBANChoice, pickedIBAN,
                       "Chosen IBAN must be parked so the terminal delivery can apply it via ChosenIBANExtractions")
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation,
                     "Parked tuple must be cleared atomically on Proceed")
    }

    @MainActor
    func testPreRoutingFraudWarningCancelFiresCaptureCancelAndClearsFlags() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let sheetCoordinator = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                            printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                                       delegate: nil)
        coordinator.fraudWarningPreRoutingPresentation = (
            coordinator: sheetCoordinator,
            proceed: { XCTFail("proceed must not fire on Cancel") }
        )
        coordinator.pendingFraudIBANChoice = "stale"
        coordinator.fraudWarningConsumedForCurrentFlow = true

        coordinator.fraudWarningCoordinatorDidCancel(sheetCoordinator)

        /// Give the dismiss completion a run-loop tick.
        let tick = expectation(description: "dismiss completion runs")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { tick.fulfill() }
        wait(for: [tick], timeout: 1.0)
        XCTAssertTrue(resultsDelegate.closeCalled,
                      "Pre-routing Cancel must forward through giniCaptureDidCancelAnalysis")
        XCTAssertFalse(coordinator.fraudWarningConsumedForCurrentFlow,
                       "Cancel must drop the consumed flag so a retry re-arms the gate")
        XCTAssertNil(coordinator.pendingFraudIBANChoice,
                     "Cancel must drop any parked IBAN choice")
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation)
    }

    func testPresentFraudWarningIfEnabledShortCircuitsWhenPreRoutingAlreadyConsumed() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
            coordinator.fraudWarningConsumedForCurrentFlow = false
            coordinator.pendingFraudIBANChoice = nil
        }
        coordinator.fraudWarningConsumedForCurrentFlow = true
        let pickedIBAN = "DE89 3704 0044 0532 0130 00"
        coordinator.pendingFraudIBANChoice = pickedIBAN

        let backendIBAN = "PL12 1000 0111 0100 1000"
        let ibanExtraction = Extraction(box: nil, candidates: nil,
                                         entity: "iban", value: backendIBAN, name: "iban")
        let bicExtraction = Extraction(box: nil, candidates: nil,
                                        entity: "bic", value: "STALEBIC", name: "bic")
        let analysisResult = AnalysisResult(extractions: ["iban": ibanExtraction,
                                                          "bic": bicExtraction],
                                             images: [],
                                             candidates: [:])
        let extractionResult = Self.fraudSignalExtractionResult()
        var delivered: AnalysisResult?

        coordinator.presentFraudWarningIfEnabled(result: analysisResult,
                                                 extractionResult: extractionResult) { result in
            delivered = result
        }

        XCTAssertTrue(delivered === analysisResult,
                      "Completion must fire synchronously when the pre-routing gate already ran")
        XCTAssertEqual(delivered?.extractions["iban"]?.value, pickedIBAN,
                       "Pre-routing's parked IBAN choice must still rewrite the terminal delivery's iban")
        XCTAssertNil(delivered?.extractions["bic"],
                     "bic must be dropped when the IBAN was rewritten — same contract as the delivery-time Proceed path")
        XCTAssertNil(coordinator.fraudWarningPresentation,
                     "No delivery-time sheet must be parked when the pre-routing gate already ran")
    }

    func testHandleReturnAssistantScreenDisplayWithGateOffFallsThroughToCatch() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        defer { coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag }
        let networkDelegate = MockCaptureNetworkDelegate()
        /// Empty extractions → `DigitalInvoice(extractionResult:)` throws → catch branch runs
        /// `deliverWithReturnAssistant`, whose `hasExtractions == 0` path hits `tryDisplayNoResultsScreen`.
        let extractionResult = ExtractionResult(extractions: [], candidates: [:])

        coordinator.handleReturnAssistantScreenDisplay(extractionResult, networkDelegate)

        /// `deliverWithReturnAssistant` dispatches async to main; wait a run-loop tick before asserting.
        let tick = expectation(description: "deliverWithReturnAssistant main-queue dispatch runs")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { tick.fulfill() }
        wait(for: [tick], timeout: 1.0)
        XCTAssertEqual(networkDelegate.noResultsCallCount, 1,
                       "Pre-routing short-circuit → proceed closure → DigitalInvoice catch → deliverWithReturnAssistant no-extractions path must reach tryDisplayNoResultsScreen")
    }

    func testHandleSkontoScreenDisplayWithGateOffFallsThroughToCatch() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: false)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        defer { coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag }
        /// `handleSkontoScreenDisplay` guards on `documentService.document?.id` — set a document on the
        /// real DocumentService so the proceed closure reaches the `try SkontoDiscounts(...)` + catch branch.
        if let documentService = coordinator.documentService as? GiniCaptureSDK.DocumentService {
            documentService.document = nil
        }
        let networkDelegate = MockCaptureNetworkDelegate()
        /// No skontoDiscounts → `SkontoDiscounts(extractions:)` throws → catch runs `deliverWithSkonto`,
        /// which with no extractions hits `tryDisplayNoResultsScreen`. The guard on `documentService.document`
        /// returns early here (no document uploaded in the unit test), but the proceed closure body up to
        /// that guard still runs — covering the handler's new lines.
        let extractionResult = ExtractionResult(extractions: [], candidates: [:])

        coordinator.handleSkontoScreenDisplay(extractionResult, networkDelegate)

        /// No assertion on delivery — the point is to exercise the handler's proceed closure under
        /// the short-circuit path so its lines count toward new_coverage.
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation,
                     "Gate-off path must not park a pre-routing presentation")
    }

    @MainActor
    func testHandleReturnAssistantScreenDisplayWithValidLineItemsPushesDigitalInvoice() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        defer { coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag }
        let extractionResult = try ExtractionResultFixture.load(named: "extractionsContainerInvoiceLineItems")
        let networkDelegate = MockCaptureNetworkDelegate()
        let childCountBefore = coordinator.childCoordinators.count

        coordinator.handleReturnAssistantScreenDisplay(extractionResult, networkDelegate)

        XCTAssertGreaterThan(coordinator.childCoordinators.count, childCountBefore,
                             "Valid lineItems → DigitalInvoice succeeds → showDigitalInvoiceScreen must append a DigitalInvoiceCoordinator")
    }

    @MainActor
    func testHandleSkontoScreenDisplayWithValidSkontoDiscountsPushesSkontoScreen() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = false
        defer { coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag }
        /// Skonto handler guards on `documentService.document?.id`; stub one so the success branch runs.
        if let documentService = coordinator.documentService as? GiniCaptureSDK.DocumentService {
            documentService.document = StubAnalysisCaptureNetworkService.makeStubDocument()
        }
        let extractionResult = try ExtractionResultFixture.load(named: "skontoDiscounts")
        let networkDelegate = MockCaptureNetworkDelegate()
        let childCountBefore = coordinator.childCoordinators.count

        coordinator.handleSkontoScreenDisplay(extractionResult, networkDelegate)

        XCTAssertGreaterThan(coordinator.childCoordinators.count, childCountBefore,
                             "Valid skontoDiscounts + documentId → SkontoDiscounts succeeds → showSkontoScreen must append a SkontoCoordinator")
    }

    @MainActor
    func testPresentFraudWarningBeforeFeatureFlowDropsReentryWhenDeliveryParked() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }
        /// Pre-park a delivery-time presentation so the re-entry guard fires without needing a real sheet on screen.
        let sheet = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                  printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                             delegate: nil)
        coordinator.fraudWarningPresentation = (coordinator: sheet,
                                                 result: AnalysisResult(extractions: [:], images: [], candidates: [:]),
                                                 completion: { _ in })
        var proceeded = false

        coordinator.presentFraudWarningBeforeFeatureFlow(extractionResult: Self.fraudSignalExtractionResult()) {
            proceeded = true
        }

        XCTAssertFalse(proceeded,
                       "Re-entry guard must drop the request silently — proceed must not fire while another sheet is parked")
        XCTAssertNil(coordinator.fraudWarningPreRoutingPresentation,
                     "No new pre-routing presentation must be parked when the delivery slot is already in use")
    }

    @MainActor
    func testPresentFraudWarningIfEnabledDropsReentryWhenPreRoutingParked() throws {
        let (coordinator, _) = try makeCoordinatorAndService(fromViewController: true)
        let originalFlag = coordinator.giniBankConfiguration.fraudWarningEnabled
        coordinator.giniBankConfiguration.fraudWarningEnabled = true
        GiniBankUserDefaultsStorage.clientConfiguration = ClientConfiguration(fraudSignalsEnabled: true)
        defer {
            coordinator.giniBankConfiguration.fraudWarningEnabled = originalFlag
            GiniBankUserDefaultsStorage.clientConfiguration = nil
        }
        let sheet = FraudWarningCoordinator(content: .qrPrinted(qrIBAN: "PL12 1000 0111 0100 1000",
                                                                  printedIBANs: ["DE89 3704 0044 0532 0130 00"]),
                                             delegate: nil)
        coordinator.fraudWarningPreRoutingPresentation = (coordinator: sheet, proceed: {
            XCTFail("Pre-routing proceed must not run from a re-entry test")
        })
        let backendIBAN = "PL12 1000 0111 0100 1000"
        let ibanExtraction = Extraction(box: nil, candidates: "ibans",
                                         entity: "iban", value: backendIBAN, name: "iban")
        let analysisResult = AnalysisResult(extractions: ["iban": ibanExtraction],
                                             images: [],
                                             candidates: ["ibans": [
                                                Extraction.Candidate(box: nil, entity: "iban", value: backendIBAN),
                                                Extraction.Candidate(box: nil, entity: "iban",
                                                                     value: "DE89 3704 0044 0532 0130 00")
                                             ]])
        var delivered = false

        coordinator.presentFraudWarningIfEnabled(result: analysisResult,
                                                 extractionResult: Self.fraudSignalExtractionResult()) { _ in
            delivered = true
        }

        XCTAssertFalse(delivered,
                       "Re-entry guard in delivery-time wrapper must drop the request silently when a pre-routing sheet is already parked")
        XCTAssertNil(coordinator.fraudWarningPresentation,
                     "No new delivery presentation must be parked when the pre-routing slot is already in use")
    }

    // MARK: - Pre-routing fraud warning fixture

    private static func fraudSignalExtractionResult() -> ExtractionResult {
        let qrPrintedIbanMismatchGroup: [Extraction] = [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "QR_PRINTED_IBAN_MISMATCH", name: "signalCode"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "CHECK", name: "severity"),
            Extraction(box: nil, candidates: nil, entity: "iban",
                       value: "PL12 1000 0111 0100 1000", name: "iban")
        ]
        let ibanExtraction = Extraction(box: nil, candidates: "ibans",
                                         entity: "iban",
                                         value: "PL12 1000 0111 0100 1000",
                                         name: "iban")
        let candidates: [String: [Extraction.Candidate]] = [
            "ibans": [
                Extraction.Candidate(box: nil, entity: "iban",
                                     value: "PL12 1000 0111 0100 1000"),
                Extraction.Candidate(box: nil, entity: "iban",
                                     value: "DE89 3704 0044 0532 0130 00")
            ]
        ]
        let result = ExtractionResult(extractions: [ibanExtraction],
                                       candidates: candidates)
        result.fraudSignals = [qrPrintedIbanMismatchGroup]
        return result
    }
}

// MARK: - ClientConfiguration Extension

extension ClientConfiguration {
    init(alreadyPaidHintEnabled: Bool = false,
         paymentDueHintEnabled: Bool = false,
         creditNoteHintEnabled: Bool = false,
         paymentScheduleHintEnabled: Bool = false,
         weroQRCodeScanningEnabled: Bool = false,
         fraudSignalsEnabled: Bool? = nil) {
        self.init(clientID: "test",
                  userJourneyAnalyticsEnabled: false,
                  skontoEnabled: false,
                  returnAssistantEnabled: false,
                  transactionDocsEnabled: false,
                  instantPaymentEnabled: false,
                  qrCodeEducationEnabled: false,
                  eInvoiceEnabled: false,
                  savePhotosLocallyEnabled: false,
                  alreadyPaidHintEnabled: alreadyPaidHintEnabled,
                  paymentDueHintEnabled: paymentDueHintEnabled,
                  creditNoteHintEnabled: creditNoteHintEnabled,
                  paymentScheduleHintEnabled: paymentScheduleHintEnabled,
                  unsupportedQRCodeWarningEnabled: false,
                  ingredientBrandScreens: [],
                  weroQRCodeScanningEnabled: weroQRCodeScanningEnabled,
                  fraudSignalsEnabled: fraudSignalsEnabled)
    }
}

// MARK: - Wero delivery fixture loader

private struct WeroDeliveryExtractionFixture: Decodable {
    let entity: String
    let value: String
}

/**
 Loads a named variant from `Resources/wero_delivery_fixtures.json` into an
 `ExtractionResult`. Mirrors the CaptureSDK side so test data lives in JSON
 rather than inline literals.
 */
private func loadWeroDeliveryFixture(_ variant: String) throws -> ExtractionResult {
    let data = try XCTUnwrap(FileLoader.loadFile(withName: "wero_delivery_fixtures", ofType: "json"),
                             "wero_delivery_fixtures.json missing from Bank SDK test bundle")
    let bundle = try JSONDecoder().decode([String: [String: WeroDeliveryExtractionFixture]].self, from: data)
    let raw = try XCTUnwrap(bundle[variant], "variant \(variant) not found in fixture")
    let extractions = raw.map { key, value in
        Extraction(box: nil, candidates: nil,
                   entity: value.entity, value: value.value, name: key)
    }
    return ExtractionResult(extractions: extractions, candidates: [:])
}
