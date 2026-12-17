//
//  GiniPayBankNetworkingScreenApiCoordinator.swift
//  GiniBank
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//
// swiftlint:disable file_length
import UIKit
import GiniCaptureSDK
import GiniBankAPILibrary
import GiniUtilites

protocol Coordinator: AnyObject {
    var rootViewController: UIViewController { get }
    var childCoordinators: [Coordinator] { get set }
}

open class GiniBankNetworkingScreenApiCoordinator: GiniScreenAPICoordinator, GiniCaptureDelegate {
    /**
     Represents the payment state of a document.
     Used internally to distinguish between already-paid and pending-payment states.
     */
    internal enum PaymentStatus: String {
        case paid
        case toBePaid = "tobepaid"
    }

    static var currentCoordinator: GiniBankNetworkingScreenApiCoordinator?
    var childCoordinators: [Coordinator] = []

    weak var resultsDelegate: GiniCaptureResultsDelegate?
    let documentService: DocumentServiceProtocol
    private var configurationService: ClientConfigurationServiceProtocol?
    private var analyticsService: AnalyticsServiceProtocol?
    var giniBankConfiguration = GiniBankConfiguration.shared

    /** Retains the fraud warning Coordinator (so its weak delegate stays live) and parks the delivery while the warning is on screen. Cleared atomically on Cancel/Proceed. */
    var fraudWarningPresentation: (coordinator: FraudWarningCoordinator,
                                   result: AnalysisResult,
                                   completion: (AnalysisResult) -> Void)?

    /** Parks the pre-routing fraud warning before the Return Assistant / Skonto feature screen is shown. Cleared atomically on Cancel/Proceed. */
    var fraudWarningPreRoutingPresentation: (coordinator: FraudWarningCoordinator,
                                             proceed: () -> Void)?

    /** IBAN the user picked on the pre-routing fraud warning. Carried across the feature-flow screens so the terminal `deliverWithReturnAssistant` / `deliverWithSkonto` still rewrites `iban` + drops `bic` via `ChosenIBANExtractions.apply`. Cleared at each new routing attempt and after delivery / cancellation. */
    var pendingFraudIBANChoice: String?

    /** True once the fraud warning has been presented and the user has chosen Proceed for the current analysis attempt. Short-circuits any later `presentFraudWarningIfEnabled` call so the delivery-time wrap never re-prompts after a pre-routing warning. Reset at the top of `presentNextScreen`. */
    var fraudWarningConsumedForCurrentFlow: Bool = false


    /** Internal coordinator for managing transaction documents, conforming to `TransactionDocsDataInternalProtocol`.
     Provides access to internal methods like retrieving the view model, deleting documents, and loading document data.
     This is cast from the public-facing protocol for internal SDK use only.
     */
    private var transactionDocsDataCoordinator: TransactionDocsDataInternalProtocol? {
        return GiniBankConfiguration
            .shared.transactionDocsDataCoordinator as? TransactionDocsDataInternalProtocol
    }

    /**
     Initializes a new instance of GiniBankNetworkingScreenApiCoordinator.

     - Parameters:
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The Gini Bank configuration to set.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
        - lib: An instance of `GiniBankAPI` used to access document and payment services.
     */

    private init(resultsDelegate: GiniCaptureResultsDelegate,
                 configuration: GiniBankConfiguration,
                 documentMetadata: Document.Metadata?,
                 trackingDelegate: GiniCaptureTrackingDelegate?,
                 lib: GiniBankAPI) {
        documentService = DocumentService(lib: lib, metadata: Self.makeMetadata(with: documentMetadata))
        configurationService = lib.configurationService()
        analyticsService = lib.analyticService()
        let captureConfiguration = configuration.captureConfiguration()
        super.init(withDelegate: nil, giniConfiguration: captureConfiguration)

        visionDelegate = self
        GiniBank.setConfiguration(configuration)
        giniBankConfiguration = configuration
        giniBankConfiguration.documentService = documentService
        self.resultsDelegate = resultsDelegate
        self.trackingDelegate = trackingDelegate

        applyProductTagOverrides()
    }

    /**
     Initializes a new instance of GiniBankNetworkingScreenApiCoordinator.

     - Parameters:
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The Gini Bank configuration to set.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
        - captureNetworkService: The network service implementation used to communicate with the Gini API.
        - configurationService: Optional configuration service used to fetch remote feature flags or settings.
     */
    public init(resultsDelegate: GiniCaptureResultsDelegate,
                configuration: GiniBankConfiguration,
                documentMetadata: Document.Metadata?,
                trackingDelegate: GiniCaptureTrackingDelegate?,
                captureNetworkService: GiniCaptureNetworkService,
                configurationService: ClientConfigurationServiceProtocol?) {
        documentService = DocumentService(giniCaptureNetworkService: captureNetworkService,
                                          metadata: Self.makeMetadata(with: documentMetadata))
        self.configurationService = configurationService
        let captureConfiguration = configuration.captureConfiguration()

        super.init(withDelegate: nil,
                   giniConfiguration: captureConfiguration)

        giniBankConfiguration = configuration
        giniBankConfiguration.documentService = documentService
        GiniBank.setConfiguration(configuration)
        visionDelegate = self
        self.resultsDelegate = resultsDelegate
        self.trackingDelegate = trackingDelegate

        applyProductTagOverrides()
    }

    /**
     Initializes a new instance of GiniBankNetworkingScreenApiCoordinator.

     - Parameters:
        - client: The client object containing the client ID, secret, and domain for authenticating with the Gini API.
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The Gini Bank configuration to set.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - api: The API domain to use for Gini Bank API requests.
        - userApi: The user API domain to use for user-related requests.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
     */
    convenience init(client: Client,
                     resultsDelegate: GiniCaptureResultsDelegate,
                     configuration: GiniBankConfiguration,
                     documentMetadata: Document.Metadata?,
                     api: APIDomain,
                     userApi: UserDomain,
                     trackingDelegate: GiniCaptureTrackingDelegate?) {
        var builder = GiniBankAPI.Builder(client: client, api: api, userApi: userApi)

        // Flow custom network provider if configured
        if let networkProvider = configuration.customNetworkProvider {
            builder = builder.setCustomNetworkProvider(networkProvider)
        }

        let lib = builder.build()

        self.init(resultsDelegate: resultsDelegate,
                  configuration: configuration,
                  documentMetadata: documentMetadata,
                  trackingDelegate: trackingDelegate,
                  lib: lib)
    }

    /**
     Initializes a new instance of GiniBankNetworkingScreenApiCoordinator using an `AlternativeTokenSource`.

     This initializer creates a `GiniBankAPI` instance using a custom token source for authentication

     - Parameters:
        - tokenSource: The alternative token source used to fetch access tokens for authenticating with the Gini API.
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The Gini Bank configuration to set.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
     */
    convenience init(alternativeTokenSource tokenSource: AlternativeTokenSource,
                     resultsDelegate: GiniCaptureResultsDelegate,
                     configuration: GiniBankConfiguration,
                     documentMetadata: Document.Metadata?,
                     trackingDelegate: GiniCaptureTrackingDelegate?) {
        var builder = GiniBankAPI.Builder(alternativeTokenSource: tokenSource)

        // Flow custom network provider if configured
        if let networkProvider = configuration.customNetworkProvider {
            builder = builder.setCustomNetworkProvider(networkProvider)
        }

        let lib = builder.build()

        self.init(resultsDelegate: resultsDelegate,
                  configuration: configuration,
                  documentMetadata: documentMetadata,
                  trackingDelegate: trackingDelegate,
                  lib: lib)
    }

    // MARK: Pinning certificates
    /**
     Initializes a new instance of GiniBankNetworkingScreenApiCoordinator using Pinning certificates.

     - Parameters:
        - client: The client object containing the client ID, secret, and domain for authenticating with the Gini API.
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The gini bank configuration to set.
        - pinningConfig: The SSL pinning configuration for secure communication with the Gini API.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - api: The API domain to use for Gini Bank API requests.
        - userApi: The user API domain to use for user-related requests.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
     */
    convenience init(client: Client,
                     resultsDelegate: GiniCaptureResultsDelegate,
                     configuration: GiniBankConfiguration,
                     pinningConfig: [String: [String]],
                     documentMetadata: Document.Metadata?,
                     api: APIDomain,
                     userApi: UserDomain,
                     trackingDelegate: GiniCaptureTrackingDelegate?) {
        var builder = GiniBankAPI.Builder(client: client,
                                          api: api,
                                          userApi: userApi,
                                          pinningConfig: pinningConfig)

        // Flow custom network provider if configured
        if let networkProvider = configuration.customNetworkProvider {
            builder = builder.setCustomNetworkProvider(networkProvider)
        }

        let lib = builder.build()

        self.init(resultsDelegate: resultsDelegate,
                  configuration: configuration,
                  documentMetadata: documentMetadata,
                  trackingDelegate: trackingDelegate,
                  lib: lib)
    }

     /**
      Initializes a new instance of GiniBankNetworkingScreenApiCoordinator using an `AlternativeTokenSource`.

      This initializer creates a `GiniBankAPI` instance using a custom token source for authentication

      - Parameters:
        - tokenSource: The alternative token source used to fetch access tokens for authenticating with the Gini API.
        - resultsDelegate: Results delegate object where you can get the results of the analysis.
        - configuration: The Gini Bank configuration to set.
        - pinningConfig: The SSL pinning configuration for secure communication with the Gini API.
        - documentMetadata: Additional HTTP headers to send when uploading documents.
        - trackingDelegate: Optional delegate for tracking user interactions within the SDK.
      */
    convenience init(alternativeTokenSource tokenSource: AlternativeTokenSource,
                     resultsDelegate: GiniCaptureResultsDelegate,
                     configuration: GiniBankConfiguration,
                     pinningConfig: [String: [String]],
                     documentMetadata: Document.Metadata?,
                     trackingDelegate: GiniCaptureTrackingDelegate?) {
        var builder = GiniBankAPI.Builder(alternativeTokenSource: tokenSource, pinningConfig: pinningConfig)

        // Flow custom network provider if configured
        if let networkProvider = configuration.customNetworkProvider {
            builder = builder.setCustomNetworkProvider(networkProvider)
        }

        let lib = builder.build()

        self.init(resultsDelegate: resultsDelegate,
                  configuration: configuration,
                  documentMetadata: documentMetadata,
                  trackingDelegate: trackingDelegate,
                  lib: lib)
    }

    private func deliver(result: ExtractionResult, analysisDelegate: AnalysisDelegate) {
        let hasExtractions = result.extractions.count > 0

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if hasExtractions {
                let images = self.pages.compactMap { $0.document.previewImage }
                let extractions: [String: Extraction] = Dictionary(uniqueKeysWithValues: result.extractions.compactMap {
                    guard let name = $0.name else { return nil }

                    return (name, $0)
                })

                let extractionResult = result
                let result = AnalysisResult(extractions: extractions,
                                            lineItems: result.lineItems,
                                            images: images,
                                            candidates: result.candidates)

                let documentService = self.documentService

                self.presentFraudWarningIfEnabled(result: result,
                                                  extractionResult: extractionResult) { [weak self] result in
                    guard let self = self else { return }
                    self.resultsDelegate?.giniCaptureAnalysisDidFinishWith(result: result)
                    documentService.resetToInitialState()
                }
            } else {
                analysisDelegate.tryDisplayNoResultsScreen()
                self.documentService.resetToInitialState()
            }
        }
    }

    public func didPressEnterManually() {
        self.resultsDelegate?.giniCaptureDidEnterManually()
    }

    /**
     Starts the SDK, optionally with pre-loaded documents.
     Fetches remote configuration and initialises analytics before presenting the capture flow.
     - Parameters:
       - documents: Optional documents to pre-load into the capture flow.
       - animated: Specifies whether the initial screen transition is animated.
     - Returns: The root `UIViewController` of the SDK capture flow.
     */
    public func startSDK(withDocuments documents: [GiniCaptureDocument]?, animated: Bool = false) -> UIViewController {
        Self.currentCoordinator = self
        setupAnalytics(withDocuments: documents)
        configurationService?.fetchConfigurations { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let configuration):
                DispatchQueue.main.async {
                    GiniBankUserDefaultsStorage.clientConfiguration = configuration
                    GiniCaptureUserDefaultsStorage.qrCodeEducationEnabled = configuration.qrCodeEducationEnabled
                    GiniCaptureUserDefaultsStorage.eInvoiceEnabled = configuration.eInvoiceEnabled
                    GiniCaptureUserDefaultsStorage.savePhotosLocallyEnabled = configuration.savePhotosLocallyEnabled
                    GiniCaptureUserDefaultsStorage.unsupportedQRCodeWarningEnabled =
                        configuration.unsupportedQRCodeWarningEnabled
                    GiniCaptureUserDefaultsStorage.ingredientBrandScreens = configuration.ingredientBrandScreens
                    GiniCaptureUserDefaultsStorage.weroQRCodeScanningEnabled = configuration.weroQRCodeScanningEnabled
                    self.prewarmIngredientBrandIndicatorIfEnabled(for: configuration)
                    self.initializeAnalytics(with: configuration)
                }
            case .failure(let error):
                print("❌ configurationService with error: \(error)")
                // There will be no retries if the endpoint fails.
                // We will not implement any caching mechanism on our side if the request is too slow.
                // In case of a failure, the UJ analytics will remain disabled for that session.
            }
        }
        return start(withDocuments: documents, animated: animated)
    }

    /**
     Warm the branded-indicator HEIC cache off-main so the first Analysis
     / QR-overlay entry hits it synchronously (avoids a ~1.5–2 s stall).
     */
    private func prewarmIngredientBrandIndicatorIfEnabled(for configuration: ClientConfiguration) {
        guard !configuration.ingredientBrandScreens.isEmpty else { return }
        Task { await PoweredByGiniLoadingIndicatorView.prewarm() }
    }

    public static func closeSDK() {
        currentCoordinator?.finishWithCancellation()
        currentCoordinator?.giniBankConfiguration.cleanup()
        currentCoordinator = nil
    }
}

// MARK: - GiniCaptureDelegate
extension GiniBankNetworkingScreenApiCoordinator {
    public func didCapture(document: GiniCaptureDocument, networkDelegate: GiniCaptureNetworkDelegate) {
        // Common logic for creating extractions
        func createExtractions(for key: String, from document: GiniQRCodeDocument) -> [Extraction] {
            return document.extractedParameters.compactMap {
                Extraction(box: nil, candidates: nil,
                           entity: key,
                           value: $0.value,
                           name: key)
            }
        }

        // Common logic for delivering the result
        func deliverExtractionResult(for key: String, document: GiniQRCodeDocument) {
            let extractions = createExtractions(for: key, from: document)
            let extractionResult = ExtractionResult(extractions: extractions,
                                                    lineItems: [],
                                                    candidates: [:])
            deliver(result: extractionResult, analysisDelegate: networkDelegate)
        }

        // The EPS QR codes are a special case, since they don't have to be analyzed by the Gini Bank API and therefore,
        // they are ready to be delivered after capturing them.
        if let qrCodeDocument = document as? GiniQRCodeDocument,
           let format = qrCodeDocument.qrCodeFormat,
           format == .eps4mobile {
            deliverExtractionResult(for: QRCodesExtractor.epsCodeUrlKey, document: qrCodeDocument)
            return
        }

        // When an non reviewable document or an image in multipage mode is captured,
        // it has to be uploaded right away.
        if giniConfiguration.multipageEnabled || !document.isReviewable {
            if (document as? GiniImageDocument)?.isFromOtherApp ?? false {
                uploadAndStartAnalysisWithReturnAssistant(document: document,
                                                          networkDelegate: networkDelegate,
                                                          uploadDidFail: {
                    self.didCapture(document: document, networkDelegate: networkDelegate)
                })
                return
            }
            if !document.isReviewable {
                uploadAndStartAnalysisWithReturnAssistant(document: document,
                                                          networkDelegate: networkDelegate,
                                                          uploadDidFail:{
                    self.didCapture(document: document, networkDelegate: networkDelegate)
                })
            } else if giniConfiguration.multipageEnabled {
                // When multipage is enabled the document upload result should be communicated to the network delegate
                uploadWithReturnAssistant(document: document,
                                          didComplete: networkDelegate.uploadDidComplete,
                                          didFail: networkDelegate.uploadDidFail)
            }
        }
    }

    public func didReview(documents: [GiniCaptureDocument], networkDelegate: GiniCaptureNetworkDelegate) {
        // It is necessary to check the order when using multipage before
        // creating the composite document
        if giniConfiguration.multipageEnabled {
            documentService.sortDocuments(withSameOrderAs: documents)
        }

        // And review the changes for each document recursively.
        for document in (documents.compactMap { $0 as? GiniImageDocument }) {
            documentService.update(imageDocument: document)
        }

        // In multipage mode the analysis can be triggered once the documents have been uploaded.
        // However, in single mode, the analysis can be triggered right after capturing the image.
        // That is why the document upload shuld be done here and start the analysis afterwards
        if giniConfiguration.multipageEnabled {
            startAnalysisWithReturnAssistant(networkDelegate: networkDelegate)
        } else {
            uploadAndStartAnalysisWithReturnAssistant(document: documents[0],
                                                      networkDelegate: networkDelegate,
                                                      uploadDidFail: {
                self.didReview(documents: documents, networkDelegate: networkDelegate)
            })
        }
    }

    public func didCancelCapturing() {
        resultsDelegate?.giniCaptureDidCancelAnalysis()
    }

    public func didCancelReview(for document: GiniCaptureDocument) {
        documentService.remove(document: document)
    }

    public func didCancelAnalysis() {
        // Cancel analysis process to avoid unnecessary network calls.
        if pages.type == .image {
            documentService.cancelAnalysis()
        } else {
            documentService.resetToInitialState()
        }
    }
}

// MARK: - Analytics Handling Extension

private extension GiniBankNetworkingScreenApiCoordinator {

    private func setupAnalytics(withDocuments documents: [GiniCaptureDocument]?) {
        // Clean the GiniAnalyticsManager properties and events queue between SDK sessions.
        // The `cleanManager` method of `GiniAnalyticsManager` is called to ensure that properties and events
        // are reset between SDK sessions. This is particularly important when the SDK is reopened using
        // the `openWith` flow after it has already been opened for the first time. Without this reset,
        // residual properties and events from the previous session could lead to incorrect analytics data.
        GiniAnalyticsManager.cleanManager()

        // Set new sessionId every time the SDK is initialized
        GiniAnalyticsManager.setSessionId()

        var entryPointValue = GiniEntryPointAnalytics.makeFrom(entryPoint: giniConfiguration.entryPoint).rawValue
        if let documents = documents, !documents.isEmpty, !documents.containsDifferentTypes {
            entryPointValue = GiniEntryPointAnalytics.openWith.rawValue
        }
        GiniAnalyticsManager.registerSuperProperties([.entryPoint: entryPointValue])
        GiniAnalyticsManager.track(event: .sdkOpened, screenName: nil)
    }

    private func initializeAnalytics(with configuration: ClientConfiguration) {
        let analyticsEnabled = configuration.userJourneyAnalyticsEnabled
        let analyticsConfiguration = GiniAnalyticsConfiguration(clientID: configuration.clientID,
                                                                userJourneyAnalyticsEnabled: analyticsEnabled)

        GiniAnalyticsManager.trackUserProperties([.returnAssistantEnabled: configuration.returnAssistantEnabled,
                                                  .bankSDKVersion: GiniBankSDKVersion,
                                                  .instantPaymentEnabled: configuration.instantPaymentEnabled])
        GiniAnalyticsManager.initializeAnalytics(with: analyticsConfiguration,
                                                 analyticsAPIService: analyticsService)
    }

    private func sendAnalyticsEventSDKClose() {
        let properties: [GiniAnalyticsProperty] = [GiniAnalyticsProperty(key: .status, value: "successful")]
        GiniAnalyticsManager.track(event: .sdkClosed, properties: properties)
    }

    private func setDocumentIdAsUserProperty() {
        guard let documentId = documentService.document?.id else { return }
        GiniAnalyticsManager.registerSuperProperties([.documentId: documentId])
    }
}

// MARK: - Return Assistant
private extension GiniBankNetworkingScreenApiCoordinator {

    // MARK: - Start Analysis with Return Assistant or Skonto

    private func startAnalysisWithReturnAssistant(networkDelegate: GiniCaptureNetworkDelegate) {
        documentService.startAnalysis { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let extractionResult):
                self.handleAnalysisSuccess(extractionResult, networkDelegate: networkDelegate)
            case .failure(let error):
                guard error != .requestCancelled else { return }

                DispatchQueue.main.async { [weak self] in
                    self?.displayError(errorType: ErrorType(error: error), animated: true)
                }
            }
        }
    }

    private func handleAnalysisSuccess(_ extractionResult: ExtractionResult,
                                       networkDelegate: GiniCaptureNetworkDelegate) {
        let mapped = GiniNetworkingScreenAPICoordinator.mapWeroExtractionsIfApplicable(extractionResult,
                                                                                      pages: pages)
        setDocumentIdAsUserProperty()
        Task {
            await self.handleSuccessfulAnalysis(with: mapped, networkDelegate: networkDelegate)
        }
    }

    // handleSuccessfulAnalysis runs entirely on the main actor.
    @MainActor
    private func handleSuccessfulAnalysis(with extractionResult: ExtractionResult,
                                          networkDelegate: GiniCaptureNetworkDelegate) async {
        if let analysisVC = screenAPINavigationController.children.last as? AnalysisViewController {
            await analysisVC.waitUntilAnimationCompleted()
        } else if let qrCodeVC = screenAPINavigationController.children.last as? QRCodeEducationPresenting,
                  let task = qrCodeVC.educationTask {
            _ = await task.value
        }

        /// Confirmed Wero: URL is complete payment info — skip invoice flows.
        let weroKey = QRCodesExtractor.weroPaymentQRCodeUrlKey
        if extractionResult.extractions.contains(where: {
            $0.name == weroKey || $0.entity == weroKey
        }) {
            deliverWeroResult(extractionResult)
            return
        }

        presentNextScreen(extractionResult: extractionResult, delegate: networkDelegate)
    }

    /**
     Delivers a Wero result through the results callback and resets the
     document service, bypassing feature flows. URL-only shape matching
     EPS: no document, images or line items.
     */
    @MainActor
    private func deliverWeroResult(_ extractionResult: ExtractionResult) {
        let extractions: [String: Extraction] = Dictionary(uniqueKeysWithValues: extractionResult.extractions.compactMap {
            guard let name = $0.name else { return nil }
            return (name, $0)
        })
        let analysisResult = AnalysisResult(extractions: extractions,
                                            lineItems: [],
                                            images: [],
                                            document: nil,
                                            candidates: extractionResult.candidates)
        presentFraudWarningIfEnabled(result: analysisResult,
                                     extractionResult: extractionResult) { [weak self] analysisResult in
            guard let self = self else { return }
            self.resultsDelegate?.giniCaptureAnalysisDidFinishWith(result: analysisResult)
            self.documentService.resetToInitialState()
        }
    }

    @MainActor
    private func presentNextScreen(extractionResult: ExtractionResult,
                                   delegate: GiniCaptureNetworkDelegate) {

        /// New routing attempt — drop any stale fraud-warning state from a prior cycle.
        fraudWarningConsumedForCurrentFlow = false
        pendingFraudIBANChoice = nil

        if GiniNetworkingScreenAPICoordinator.performWeroFallbackIfNeeded(pages: pages,
                                                                          extractionResult: extractionResult,
                                                                          delegate: delegate,
                                                                          documentService: documentService) {
            return
        }

        // Cross border flow: if no crossBorderPayment extractions were returned, show
        // the no-results screen instead of delivering anything to the bank.
        if shouldShowNoResultsForCrossBorder(for: extractionResult) {
            delegate.tryDisplayNoResultsScreen()
            documentService.resetToInitialState()
            return
        }

        // Runs the feature-specific navigation flow (Return Assistant, Skonto, or Transaction docs).
        let continueWithFeatureFlow: () -> Void = { [weak self] in
            guard let self else { return }

            if shouldShowReturnAssistant(for: extractionResult) {
                handleReturnAssistantScreenDisplay(extractionResult, delegate)
                return
            }

            if shouldShowSkonto(for: extractionResult) {
                handleSkontoScreenDisplay(extractionResult, delegate)
                return
            }

            presentTransactionDocsAlert(extractionResult: extractionResult,
                                        delegate: delegate)
        }

        /// Check document status for 'Credit Note'
        if shouldProceedWithCreditNote(extractionResult) {
            presentDocumentMarkedAsCreditNoteBottomSheet(extractionResult) { [weak self] in
                guard let self else { return }
                self.presentTransactionDocsAlert(extractionResult: self.creditNoteDeliveryResult(from: extractionResult),
                                                 delegate: delegate)
            }
            return
        }

        /// Check document status for other states if the document is not a 'Credit Note'
        let documentPaymentStatus = getDocumentPaymentState(for: extractionResult)

        switch documentPaymentStatus {
        case .paid:
            // show pop up for paid invoice if determineIfAlreadyPaidHintEnabled returns true
            handlePaidCase(extractionResult, continueWithFeatureFlow)

        case .toBePaid:
            handleToBePaidCaseWithFraudWarning(extractionResult, continueWithFeatureFlow)

        case .none:
            handleSavingPhotos(for: extractionResult)
            continueWithFeatureFlow()
        }
    }

    private func shouldProceedWithCreditNote(_ result: ExtractionResult) -> Bool {
        isDocumentMarkedAsCreditNote(from: result) && determineIfCreditNoteHintEnabled()
    }

    private func handlePaidCase(_ extractionResult: ExtractionResult,
                                _ continueWithFeatureFlow: @escaping () -> Void) {
        guard determineIfAlreadyPaidHintEnabled(for: extractionResult) else {
            continueWithFeatureFlow()
            return
        }

        presentDocumentMarkedAsPaidBottomSheet(extractionResult) {
            continueWithFeatureFlow()
        }
    }

    /**
     Gate the schedule-payment / due-date hint (and the downstream feature
     flow) behind the fraud warning so the user acknowledges the IBAN
     mismatch before any payment-timing hint appears.
     */
    @MainActor
    private func handleToBePaidCaseWithFraudWarning(_ extractionResult: ExtractionResult,
                                                    _ continueWithFeatureFlow: @escaping () -> Void) {
        handleSavingPhotos(for: extractionResult)
        presentFraudWarningBeforeFeatureFlow(extractionResult: extractionResult) { [weak self] in
            guard let self else { return }
            self.handleToBePaidCase(extractionResult, continueWithFeatureFlow)
        }
    }

    private func handleSavingPhotos(for extractionResult: ExtractionResult) {
        guard let analysisVC = screenAPINavigationController.children.last as? AnalysisViewController,
        !extractionResult.extractions.isEmpty else {
            return
        }

        analysisVC.saveDocumentPhotoToGalleryIfNeeded()
    }

    // MARK: - Deliver with Return Assistant
    private func deliverWithReturnAssistant(result: ExtractionResult, analysisDelegate: AnalysisDelegate) {
        let hasExtractions = result.extractions.count > 0

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if hasExtractions {
                let images = self.pages.compactMap { $0.document.previewImage }
                let extractions: [String: Extraction] = Dictionary(uniqueKeysWithValues: result.extractions.compactMap {
                    guard let name = $0.name else { return nil }

                    return (name, $0)
                })

                let documentService = self.documentService

                let extractionResult = result
                let result = AnalysisResult(extractions: isCrossBorderPayment() ? [:] : extractions,
                                            lineItems: isCrossBorderPayment() ? nil : result.lineItems,
                                            skontoDiscounts: isCrossBorderPayment() ? nil : result.skontoDiscounts,
                                            crossBorderPayment: result.crossBorderPayment,
                                            images: images,
                                            document: documentService.document,
                                            candidates: result.candidates)
                sendAnalyticsEventSDKClose()

                let finishDelivery: () -> Void = { [weak self] in
                    guard let self else { return }
                    self.resultsDelegate?.giniCaptureAnalysisDidFinishWith(result: result)

                    if !self.isCrossBorderPayment() {
                        self.giniBankConfiguration.lineItems = result.lineItems
                        if let skontoDiscounts = result.skontoDiscounts {
                            self.giniBankConfiguration.skontoDiscounts = skontoDiscounts
                            self.sendSkontoTransferSummary(extractions: extractions)
                        }
                    }
                }

                self.presentFraudWarningIfEnabled(result: result,
                                                  extractionResult: extractionResult) { [weak self] result in
                    guard let self = self else { return }
                    finishDelivery()
                }
            } else {
                analysisDelegate.tryDisplayNoResultsScreen()
                self.documentService.resetToInitialState()
            }
        }
    }

    private func showDigitalInvoiceScreen(digitalInvoice: DigitalInvoice, analysisDelegate: AnalysisDelegate) {
        let coordinator = DigitalInvoiceCoordinator(navigationController: screenAPINavigationController,
                                                    digitalInvoice: digitalInvoice,
                                                    analysisDelegate: analysisDelegate)
        coordinator.delegate = self
        coordinator.skontoDelegate = self
        childCoordinators.append(coordinator)
        coordinator.start()
    }

    private func uploadWithReturnAssistant(document: GiniCaptureDocument,
                                           didComplete: @escaping (GiniCaptureDocument) -> Void,
                                           didFail: @escaping (GiniCaptureDocument, GiniError) -> Void) {
        documentService.upload(document: document) { result in
            switch result {
            case .success:
                didComplete(document)
            case let .failure(error):
                didFail(document, error)
            }
        }
    }

    private func uploadAndStartAnalysisWithReturnAssistant(document: GiniCaptureDocument,
                                                           networkDelegate: GiniCaptureNetworkDelegate,
                                                           uploadDidFail: @escaping () -> Void) {
        uploadWithReturnAssistant(document: document, didComplete: { _ in
            self.startAnalysisWithReturnAssistant(networkDelegate: networkDelegate)
        }, didFail: { _, error in
            DispatchQueue.main.async {
                guard error != .requestCancelled else { return }
                networkDelegate.displayError(errorType: ErrorType(error: error), animated: true)
            }
        })
    }
}

internal extension GiniBankNetworkingScreenApiCoordinator {

    func determineIfAlreadyPaidHintEnabled(for extractionResult: ExtractionResult) -> Bool {
        guard !isCrossBorderPayment() else { return false }
        let globalAlreadyPaidHintEnabled = giniBankConfiguration.alreadyPaidHintEnabled
        let clientAlreadyPaidHintEnabled = GiniBankUserDefaultsStorage.clientConfiguration?
            .alreadyPaidHintEnabled ?? false
        return globalAlreadyPaidHintEnabled && clientAlreadyPaidHintEnabled
    }

    func determineIfPaymentDueHintEnabled(for extractionResult: ExtractionResult) -> Bool {
        guard !isCrossBorderPayment() else { return false }
        let globalPaymentHintsEnabled = giniBankConfiguration.paymentDueHintEnabled
        let clientConfiguration = GiniBankUserDefaultsStorage.clientConfiguration
        let clientPaymentHintsEnabled = clientConfiguration?.paymentDueHintEnabled ?? false
        return globalPaymentHintsEnabled && clientPaymentHintsEnabled
    }

    func determineIfCreditNoteHintEnabled() -> Bool {
        let globalCreditNoteHintEnabled = giniBankConfiguration.creditNoteHintEnabled
        let clientConfiguration = GiniBankUserDefaultsStorage.clientConfiguration
        let clientCreditNoteHintEnabled = clientConfiguration?.creditNoteHintEnabled ?? false
        return globalCreditNoteHintEnabled && clientCreditNoteHintEnabled
    }

    /**
     Feature-flag gate for the Schedule Payment state. Both
     `GiniBankConfiguration` and the client configuration must opt in.
     */
    func determineIfPaymentScheduleHintEnabled() -> Bool {
        guard !isCrossBorderPayment() else { return false }
        let globalScheduleHintEnabled = giniBankConfiguration.paymentScheduleHintEnabled
        let clientScheduleHintEnabled = GiniBankUserDefaultsStorage.clientConfiguration?
            .paymentScheduleHintEnabled ?? false
        return globalScheduleHintEnabled && clientScheduleHintEnabled
    }

    /**
     Combines the feature-flag / Return-Assistant / Skonto gates with the
     `Date.isDueSoon(within: threshold)` check. Suppressed by the Schedule
     Payment state.
     */
    func shouldPresentDueDateHint(for extractionResult: ExtractionResult) -> Bool {
        guard !determineIfPaymentScheduleHintEnabled(),
              determineIfPaymentDueHintEnabled(for: extractionResult),
              let dueDate = getDocumentPaymentDueDate(for: extractionResult),
              !shouldShowReturnAssistant(for: extractionResult),
              !shouldShowSkonto(for: extractionResult) else {
            return false
        }

        return dueDate.isDueSoon(within: giniBankConfiguration.paymentDueHintThresholdDays)
    }

    /**
     Same eligibility as `shouldPresentDueDateHint`, gated on
     `determineIfPaymentScheduleHintEnabled`.
     */
    func shouldPresentSchedulePaymentHint(for extractionResult: ExtractionResult) -> Bool {
        guard determineIfPaymentScheduleHintEnabled(),
              let dueDate = getDocumentPaymentDueDate(for: extractionResult),
              !shouldShowReturnAssistant(for: extractionResult),
              !shouldShowSkonto(for: extractionResult) else {
            return false
        }

        return dueDate.isDueSoon(within: giniBankConfiguration.paymentDueHintThresholdDays)
    }

    @MainActor
    func handleToBePaidCase(_ extractionResult: ExtractionResult,
                            _ continueWithFeatureFlow: @escaping () -> Void) {
        if shouldPresentSchedulePaymentHint(for: extractionResult),
           let dueDate = getDocumentPaymentDueDate(for: extractionResult) {
            presentPaymentHintBottomSheet(
                state: .schedulePayment(formattedDueDate: dueDate.toDisplayString(),
                                        onSchedule: { [weak self] in
                                            self?.finishWithSchedulePayment(extractionResult: extractionResult)
                                        },
                                        onProceed: continueWithFeatureFlow)
            )
            return
        }

        if shouldPresentDueDateHint(for: extractionResult),
           let dueDate = getDocumentPaymentDueDate(for: extractionResult) {
            presentPaymentHintBottomSheet(
                state: .dueDate(formattedDueDate: dueDate.toDisplayString(),
                                onProceed: continueWithFeatureFlow,
                                onCancel: { [weak self] in self?.didCancelCapturing() })
            )
            return
        }

        continueWithFeatureFlow()
    }

    @MainActor
    func presentPaymentHintBottomSheet(state: PaymentHintState) {
        /// Cancel the capture-suggestions banner to avoid a VoiceOver collision.
        let analysisViewController = screenAPINavigationController.children.last as? AnalysisViewController
        analysisViewController?.removeCaptureSuggestions()

        let sheet = PaymentHintBottomSheetViewController(state: wrapStateForDismissal(state))
        sheet.isModalInPresentation = true
        sheet.presentAsBottomSheet(from: screenAPINavigationController)
    }

    /**
     Wraps the state's CTA closures with the dismiss + a11y-restore steps.
     */
    private func wrapStateForDismissal(_ state: PaymentHintState) -> PaymentHintState {
        switch state {
        case let .dueDate(formattedDueDate, onProceed, onCancel):
            return .dueDate(formattedDueDate: formattedDueDate,
                            onProceed: dismissSheet(then: onProceed),
                            onCancel: dismissSheet(then: onCancel))
        case let .schedulePayment(formattedDueDate, onSchedule, onProceed):
            return .schedulePayment(formattedDueDate: formattedDueDate,
                                    onSchedule: dismissSheet(then: onSchedule),
                                    onProceed: dismissSheet(then: onProceed))
        }
    }

    /**
     Returns a closure that restores presenter accessibility, starts the
     sheet dismissal animation, and invokes `callback` synchronously.
     Matches Android's `WarningBottomSheet.Listener` ordering
     (`onPrimaryAction()` before `dismissAllowingStateLoss()`) and avoids the
     CI-simulator stall observed when depending on
     `dismiss(animated: true) { completion }` in this presentation flow.
     */
    @MainActor
    private func dismissSheet(then callback: @escaping () -> Void) -> () -> Void {
        return { [weak self] in
            self?.screenAPINavigationController.view.accessibilityElementsHidden = false
            self?.screenAPINavigationController.dismiss(animated: true)
            callback()
        }
    }

    /**
     Terminates the capture flow with the Schedule Payment hand-off. Builds
     the same `AnalysisResult` as `deliverWithReturnAssistant`, sends the
     SDK-close analytics event, invokes
     `giniCaptureDidRequestSchedulePayment(result:)`, and resets the document
     service.
     */
    @MainActor
    private func finishWithSchedulePayment(extractionResult: ExtractionResult) {
        let extractions: [String: Extraction] = Dictionary(
            uniqueKeysWithValues: extractionResult.extractions.compactMap {
                guard let name = $0.name else { return nil }
                return (name, $0)
            }
        )
        let images = pages.compactMap { $0.document.previewImage }
        let analysisResult = AnalysisResult(extractions: isCrossBorderPayment() ? [:] : extractions,
                                            lineItems: isCrossBorderPayment() ? nil : extractionResult.lineItems,
                                            skontoDiscounts: isCrossBorderPayment() ? nil : extractionResult.skontoDiscounts,
                                            crossBorderPayment: nil,
                                            images: images,
                                            document: documentService.document,
                                            candidates: extractionResult.candidates)
        sendAnalyticsEventSDKClose()
        resultsDelegate?.giniCaptureDidRequestSchedulePayment?(result: analysisResult)
        documentService.resetToInitialState()
    }

    /**
     Returns the payment state of the document, if available.
     - Parameters:
       - extractionResult: The extraction result to inspect.
     - Returns: The `PaymentStatus` parsed from the `paymentState` extraction, or `nil` if absent.
     */
    func getDocumentPaymentState(for extractionResult: ExtractionResult) -> PaymentStatus? {
        let paymentStateValue = extractionResult.extractions
            .first(where: { $0.name == "paymentState" })?
            .value

        guard let paymentState = paymentStateValue else { return nil }

        return PaymentStatus(rawValue: paymentState.lowercased())
    }

    /**
     Returns the payment due date of the document, if available.
     - Parameters:
       - extractionResult: The extraction result to inspect.
     - Returns: The due date parsed from the `paymentDueDate` extraction, or `nil` if absent or unparseable.
     */
    func getDocumentPaymentDueDate(for extractionResult: ExtractionResult) -> Date? {
        // Searches for the extraction keyed `paymentDueDate` and parses its value as a `Date`.
        guard let dueDate = extractionResult.extractions
                .first(where: { $0.name == "paymentDueDate" })?
                .value,
              !dueDate.isEmpty else {
            // Return nil if key not found or value is empty
            return nil
        }
        return Date.date(from: dueDate)
    }

    /// Returns true if the document is marked as a Credit Note
    func isDocumentMarkedAsCreditNote(from extractionResult: ExtractionResult) -> Bool {
        /// Try to get the business document type from extractions
        let businessDocTypeValue = extractionResult.extractions
            .first(where: { $0.name == "businessDocType" })?
            .value

        guard let businessDocType = businessDocTypeValue, !businessDocType.isEmpty else {
            return false
        }

        return businessDocType.lowercased() == "creditnote"
    }

    func shouldShowReturnAssistant(for result: ExtractionResult) -> Bool {
        !isCrossBorderPayment() &&
        giniBankConfiguration.returnAssistantEnabled &&
        !(result.lineItems?.isEmpty ?? true)
    }

    func shouldShowSkonto(for result: ExtractionResult) -> Bool {
        !isCrossBorderPayment() &&
        giniBankConfiguration.skontoEnabled &&
        !(result.skontoDiscounts?.isEmpty ?? true)
    }

    func excludingAmountToPay(from extractionResult: ExtractionResult) -> ExtractionResult {
        let filteredExtractions = extractionResult.extractions.filter { $0.name != "amountToPay" }
        return ExtractionResult(extractions: filteredExtractions,
                                lineItems: extractionResult.lineItems,
                                skontoDiscounts: extractionResult.skontoDiscounts,
                                candidates: extractionResult.candidates)
    }

    /**
     Returns a copy of the extraction result with the compound extractions
     (`lineItems`, `skontoDiscounts`) removed.
     */
    func excludingCompoundExtractions(from extractionResult: ExtractionResult) -> ExtractionResult {
        return ExtractionResult(extractions: extractionResult.extractions,
                                lineItems: nil,
                                skontoDiscounts: nil,
                                candidates: extractionResult.candidates)
    }

    /**
     Builds the extraction result delivered for a confirmed credit-note document:
     compound extractions (`lineItems`, `skontoDiscounts`) are stripped so
     the Return Assistant and Skonto flows are never triggered, and `amountToPay` is removed
     so the host app does not pre-fill a payment amount for a credit note.
     */
    func creditNoteDeliveryResult(from extractionResult: ExtractionResult) -> ExtractionResult {
        let strippedResult = excludingCompoundExtractions(from: extractionResult)
        return excludingAmountToPay(from: strippedResult)
    }

    /**
     Returns true when the active product tag indicates a cross-border payment flow.
     Used to suppress SEPA-specific features (Return Assistant, Skonto, payment hints, etc).
     */
    func isCrossBorderPayment() -> Bool {
        giniBankConfiguration.productTag == .cxExtractions
    }

    /**
     Returns `true` when the active product tag is `cxExtractions` and the backend returned
     no cross-border payment extractions (nil or empty).  In this case the SDK
     must show the no-results screen and must **not** forward any extractions to
     the host app.
     */
    func shouldShowNoResultsForCrossBorder(for result: ExtractionResult) -> Bool {
        guard isCrossBorderPayment() else { return false }
        return result.crossBorderPayment == nil || result.crossBorderPayment?.isEmpty == true
    }

    /**
     Applies product-tag-driven overrides to both configuration objects after full SDK initialization.
     Must be called last in every coordinator init, after `GiniBank.setConfiguration` has run,
     to prevent `captureConfiguration()` from overwriting these values.
     */
    private func applyProductTagOverrides() {
        guard isCrossBorderPayment() else { return }
        giniBankConfiguration.qrCodeScanningEnabled = false
        giniBankConfiguration.onlyQRCodeScanningEnabled = false
        GiniConfiguration.shared.qrCodeScanningEnabled = false
        GiniConfiguration.shared.onlyQRCodeScanningEnabled = false
    }

    func presentTransactionDocsAlert(extractionResult: ExtractionResult,
                                     delegate: GiniCaptureNetworkDelegate) {
        let document = documentService.document
        handleTransactionDocsAlert(on: screenAPINavigationController,
                                   extractionResult: extractionResult,
                                   documentId: document?.id,
                                   deliveryFunction: { [weak self] result in
            guard let self else { return }
            self.deliverWithReturnAssistant(result: result, analysisDelegate: delegate)
        })
    }
}

extension GiniBankNetworkingScreenApiCoordinator: DigitalInvoiceCoordinatorDelegate {
    func didFinishAnalysis(_ coordinator: DigitalInvoiceCoordinator,
                           invoice: DigitalInvoice?,
                           analysisDelegate: GiniCaptureSDK.AnalysisDelegate) {
        guard let invoice = invoice else { return }
        let document = documentService.document
        self.handleTransactionDocsAlert(on: self.screenAPINavigationController,
                                        extractionResult: invoice.extractionResult,
                                        documentId: document?.id,
                                        deliveryFunction: { [weak self] result in
            self?.deliverWithReturnAssistant(result: result, analysisDelegate: analysisDelegate)
        })
    }

    func didCancelAnalysis(_ coordinator: DigitalInvoiceCoordinator) {
        childCoordinators = childCoordinators.filter { $0 !== coordinator }
        resultsDelegate?.giniCaptureDidCancelAnalysis()
    }
}

extension GiniBankNetworkingScreenApiCoordinator: DocumentPagesProvider {
    func getDocumentPages(completion: @escaping (Result<[Document.Page], GiniError>) -> Void) {
        documentService.pages(completion: completion)
    }

    func getDocumentPage(for pageNumber: Int,
                         size: Document.Page.Size,
                         completion: @escaping (Result<Data, GiniError>) -> Void) {
        documentService.documentPage(pageNumber: pageNumber,
                                     size: size,
                                     completion: completion)
    }
}

// MARK: - Skonto
extension GiniBankNetworkingScreenApiCoordinator {
    // MARK: - Deliver with Skonto
    private func deliverWithSkonto(result: ExtractionResult, analysisDelegate: AnalysisDelegate? = nil) {
        let hasExtractions = result.extractions.count > 0

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if hasExtractions {
                let images = self.pages.compactMap { $0.document.previewImage }
                let extractions: [String: Extraction] = Dictionary(uniqueKeysWithValues: result.extractions.compactMap {
                    guard let name = $0.name else { return nil }

                    return (name, $0)
                })

                let documentService = self.documentService

                let extractionResult = result
                let result = AnalysisResult(extractions: extractions,
                                            skontoDiscounts: result.skontoDiscounts,
                                            images: images,
                                            document: documentService.document,
                                            candidates: result.candidates)
                let finishSkontoDelivery: () -> Void = { [weak self] in
                    guard let self else { return }
                    self.resultsDelegate?.giniCaptureAnalysisDidFinishWith(result: result)

                    self.giniBankConfiguration.skontoDiscounts = result.skontoDiscounts
                    self.sendSkontoTransferSummary(extractions: extractions)
                }

                self.presentFraudWarningIfEnabled(result: result,
                                                  extractionResult: extractionResult) { [weak self] result in
                    guard let self = self else { return }
                    finishSkontoDelivery()
                }
            } else {
                analysisDelegate?.tryDisplayNoResultsScreen()
                self.documentService.resetToInitialState()
            }
        }
    }

    private func sendSkontoTransferSummary(extractions: [String: Extraction]) {
        guard let extractionAmount = ExtractionAmount.extract(from: extractions) else { return }
        let amountToPayString = extractionAmount.formattedString()
        let amountExtraction = createAmountExtraction(value: amountToPayString)
        giniBankConfiguration.sendTransferSummaryWithSkonto(amountToPayExtraction: amountExtraction,
                                                            amountToPayString: amountToPayString)
    }

    private func createAmountExtraction(value: String) -> Extraction {
        return Extraction(box: nil,
                          candidates: nil,
                          entity: "amount",
                          value: value,
                          name: "amountToPay")
    }

    private func showSkontoScreen(skontoDiscounts: SkontoDiscounts, documentId: String) {
        let coordinator = SkontoCoordinator(screenAPINavigationController,
                                            skontoDiscounts)
        coordinator.delegate = self
        childCoordinators.append(coordinator)
        coordinator.start()
    }

    private func getDocumentLayout(completion: @escaping (Result<Document.Layout, GiniError>) -> Void) {
        documentService.layout(completion: completion)
    }
}

extension GiniBankNetworkingScreenApiCoordinator: SkontoCoordinatorDelegate {
    func didFinishAnalysis(_ coordinator: SkontoCoordinator,
                           _ editedExtractionResult: GiniBankAPILibrary.ExtractionResult?) {
        guard let editedExtractionResult else { return }
        let document = documentService.document
        self.handleTransactionDocsAlert(on: self.screenAPINavigationController,
                                        extractionResult: editedExtractionResult,
                                        documentId: document?.id,
                                        deliveryFunction: { [weak self] result in
            self?.deliverWithSkonto(result: result)
        })
    }

    func didCancelAnalysis(_ coordinator: SkontoCoordinator) {
        childCoordinators = childCoordinators.filter { $0 !== coordinator }
        pages = []
        didCancelAnalysis()
        _ = start(withDocuments: nil, animated: true)
    }

    func didTapDocumentPreview(_ coordinator: Coordinator, _ skontoViewModel: SkontoViewModel) {
        let errorButtonTitle = SkontoDocumentPagesViewModel.errorButtonTitle
        let screenTitle = SkontoDocumentPagesViewModel.screenTitle
        let viewController = DocumentPagesViewController(screenTitle: screenTitle,
                                                         errorButtonTitle: errorButtonTitle)
        viewController.modalPresentationStyle = .overCurrentContext
        screenAPINavigationController.present(viewController, animated: true)

        guard let documentPagesViewModel = skontoViewModel.documentPagesViewModel else {
            handleDocumentPage(for: skontoViewModel, with: viewController)
            return
        }

        if documentPagesViewModel.processedImages.isEmpty {
            handleDocumentPage(for: skontoViewModel, with: viewController)
        } else {
            viewController.stopLoadingIndicatorAnimation()
            viewController.setData(viewModel: documentPagesViewModel)
        }
    }

    private func handleTransactionDocsAlert(on navigationController: UINavigationController,
                                            extractionResult: ExtractionResult,
                                            documentId: String?,
                                            deliveryFunction: @escaping (ExtractionResult) -> Void) {
        guard extractionResult.extractions.count > 0 else {
            deliveryFunction(extractionResult)
            return
        }

        self.handleTransactionDocsAlertIfNeeded(on: navigationController,
                                                defaultAction: { [weak self] in
            self?.giniBankConfiguration.transactionDocsDataCoordinator.transactionDocs = []
            deliveryFunction(extractionResult)
        },
                                                attachAction: { [weak self] in
            if let documentId = documentId {
                // NOTE: For now all the documents that are not PDfs will be saved with name "Document.png"
                // this should come from backend in the feature
                // for PDFs documents Gini store the original name
                let originalFileName = originalDocumentName ?? "Document.png"
                self?.giniBankConfiguration.transactionDocsDataCoordinator
                    .transactionDocs = [.init(documentId: documentId,
                                              originalFileName: originalFileName)]
                self?.setTransactionDocsDataToDisplay(with: extractionResult, for: documentId)
            } else {
                self?.giniBankConfiguration.transactionDocsDataCoordinator.transactionDocs = []
            }

            deliveryFunction(extractionResult)
        })
    }

    private func presentDocumentMarkedAsPaidBottomSheet(_ extractionResult: ExtractionResult,
                                                        onProceedTapped: @escaping () -> Void) {
        let documentWarningViewController = DocumentMarkedAsPaidViewController(onCancel: { [weak self] in
            self?.screenAPINavigationController.dismiss(animated: true) {
                self?.didCancelCapturing()
            }
        }, onProceed: { [weak self] in
            self?.handleSavingPhotos(for: extractionResult)
            self?.screenAPINavigationController.dismiss(animated: true) {
                onProceedTapped()
            }
        })

        documentWarningViewController.isModalInPresentation = true

        documentWarningViewController.presentAsBottomSheet(from: screenAPINavigationController)
    }

    private func presentDocumentMarkedAsCreditNoteBottomSheet(_ extractionResult: ExtractionResult,
                                                              onProceedTapped: @escaping () -> Void) {
        let documentWarningViewController = CreditNoteWarningViewController(onCancel: { [weak self] in
            self?.screenAPINavigationController.dismiss(animated: true) {
                self?.didCancelCapturing()
            }
        }, onProceed: { [weak self] in
            self?.handleSavingPhotos(for: extractionResult)
            self?.screenAPINavigationController.dismiss(animated: true) {
                onProceedTapped()
            }
        })

        documentWarningViewController.isModalInPresentation = true

        documentWarningViewController.presentAsBottomSheet(from: screenAPINavigationController)
    }

    private func handleDocumentPage(for skontoViewModel: SkontoViewModel,
                                    with viewController: DocumentPagesViewController) {
        createDocumentPageViewModel(from: skontoViewModel) { [weak self] result in
            guard let self = self else { return }
            viewController.stopLoadingIndicatorAnimation()
            switch result {
            case .success(let viewModel):
                viewController.setData(viewModel: viewModel)
            case .failure(let error):
                self.handleDocumentPageError(for: skontoViewModel, with: viewController, error: error)
            }
        }
    }

    private func handleDocumentPageError(for skontoViewModel: SkontoViewModel,
                                         with viewController: DocumentPagesViewController,
                                         error: GiniError) {
        viewController.setError(errorType: .init(error: error)) { [weak self] in
            guard let self = self else { return }
            viewController.startLoadingIndicatorAnimation()
            self.handleDocumentPage(for: skontoViewModel, with: viewController)
        }
    }

    private typealias SkontoDocumentPagesResult = Result<SkontoDocumentPagesViewModel, GiniError>

    private func createDocumentPageViewModel(from skontoViewModel: SkontoViewModel,
                                             completion: @escaping (SkontoDocumentPagesResult) -> Void) {
        let dispatchGroup = DispatchGroup()
        var originalSizes: [DocumentPageSize] = []
        var pageImages: [UIImage] = []
        var layoutError: GiniError?
        var documentPagesError: GiniError?

        dispatchGroup.enter()
        getDocumentLayout { result in
            switch result {
            case .success(let documentLayout):
                originalSizes = documentLayout.pages.map {
                    DocumentPageSize(width: $0.sizeX, height: $0.sizeY)
                }
            case .failure(let error):
                layoutError = error
            }
            dispatchGroup.leave()
        }

        dispatchGroup.enter()
        loadDocumentPages { result in
            switch result {
            case .success(let images):
                pageImages = images
            case .failure(let error):
                documentPagesError = error
            }
            dispatchGroup.leave()
        }

        dispatchGroup.notify(queue: .main) {
            if let layoutError = layoutError {
                completion(.failure(layoutError))
            } else if let documentPagesError = documentPagesError {
                completion(.failure(documentPagesError))
            } else {
                let extractionBoundingBoxes = skontoViewModel.extractionBoundingBoxes
                let viewModel = SkontoDocumentPagesViewModel(originalImages: pageImages,
                                                             originalSizes: originalSizes,
                                                             extractionBoundingBoxes: extractionBoundingBoxes,
                                                             amountToPay: skontoViewModel.amountToPay,
                                                             skontoAmountToPay: skontoViewModel.skontoAmountToPay,
                                                             expiryDate: skontoViewModel.dueDate)
                skontoViewModel.setDocumentPagesViewModel(viewModel)
                completion(.success(viewModel))
            }
        }
    }

    private func loadDocumentPages(completion: @escaping (Result<[UIImage], GiniError>) -> Void) {
        DocumentServiceHelper.fetchDocumentPages(from: self, completion: completion)
    }

    private func loadAllPages(pages: [Document.Page], completion: @escaping (Result<[UIImage], GiniError>) -> Void) {
        DocumentServiceHelper.loadAllPages(from: self, pages: pages, completion: completion)
    }
}

extension GiniBankNetworkingScreenApiCoordinator {
    private func setTransactionDocsDataToDisplay(with extractionResult: ExtractionResult, for documentId: String) {
        transactionDocsDataCoordinator?.loadDocumentData = { [weak self] in
            guard let viewModel = self?.transactionDocsDataCoordinator?.getTransactionDocsViewModel(),
                  let images = viewModel.cachedImages[documentId],
                  !images.isEmpty else {
                self?.loadDocumentPagesAndHandleErrors(for: documentId, with: extractionResult.extractions)
                return
            }

            let extractions = extractionResult.extractions
            self?.transactionDocsDataCoordinator?.updateTransactionDocsViewModel(with: images,
                                                                                 extractions: extractions,
                                                                                 for: documentId)
        }
    }

    private func loadDocumentPagesAndHandleErrors(for documentId: String, with extractions: [Extraction]) {
        DocumentServiceHelper.fetchDocumentPages(from: self) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.async {
                switch result {
                case .success(let images):
                    self.transactionDocsDataCoordinator?.updateTransactionDocsViewModel(
                        with: images,
                        extractions: extractions,
                        for: documentId
                    )
                case .failure(let error):
                    self.handlePreviewDocumentError(error: error)
                }
            }
        }
    }

    // MARK: - Helper Methods

    private func handlePreviewDocumentError(error: GiniError) {
        let viewModel = transactionDocsDataCoordinator?.getTransactionDocsViewModel()
        viewModel?.setPreviewDocumentError(error: error) { [weak self] in
            self?.transactionDocsDataCoordinator?.loadDocumentData?()
        }
    }
}

// MARK: - Document Metadata creation
extension GiniBankNetworkingScreenApiCoordinator {
    private static func makeMetadata(with documentMetadata: Document.Metadata?) -> Document.Metadata {
        guard var documentMetadata else {
            return .init(bankSDKVersion: GiniBankSDKVersion)
        }
        documentMetadata.addGiniBankSDKVersion(GiniBankSDKVersion)
        return documentMetadata
    }
}

extension GiniBankNetworkingScreenApiCoordinator {

    func handleReturnAssistantScreenDisplay(_ extractionResult: ExtractionResult,
                                            _ networkDelegate: GiniCaptureNetworkDelegate) {
        /// `networkDelegate` is this coordinator in Screen API use — keep both captures weak so the
        /// parked closure does not retain the SDK UI stack across the fraud-warning sheet.
        presentFraudWarningBeforeFeatureFlow(extractionResult: extractionResult) { [weak self, weak networkDelegate] in
            guard let self, let networkDelegate else { return }
            do {
                let digitalInvoice = try DigitalInvoice(extractionResult: extractionResult)
                self.showDigitalInvoiceScreen(digitalInvoice: digitalInvoice,
                                              analysisDelegate: networkDelegate)
            } catch {
                self.deliverWithReturnAssistant(result: extractionResult,
                                                analysisDelegate: networkDelegate)
            }
        }
    }

    func handleSkontoScreenDisplay(_ extractionResult: ExtractionResult,
                                   _ networkDelegate: GiniCaptureNetworkDelegate) {
        /// `networkDelegate` is this coordinator in Screen API use — keep both captures weak so the
        /// parked closure does not retain the SDK UI stack across the fraud-warning sheet.
        presentFraudWarningBeforeFeatureFlow(extractionResult: extractionResult) { [weak self, weak networkDelegate] in
            guard let self, let networkDelegate else { return }
            do {
                guard let documentId = self.documentService.document?.id else { return }
                let skontoDiscounts = try SkontoDiscounts(extractions: extractionResult)
                self.showSkontoScreen(skontoDiscounts: skontoDiscounts, documentId: documentId)
            } catch {
                self.deliverWithSkonto(result: extractionResult,
                                       analysisDelegate: networkDelegate)
            }
        }
    }
}
