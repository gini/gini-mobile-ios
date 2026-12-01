//
//  GiniBankNetworkingScreenApiCoordinator+FraudWarning.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit
import GiniBankAPILibrary
import GiniCaptureSDK
import GiniUtilites

/**
 Fraud warning presentation seam. Each of the four terminal delivery paths
 (`deliver(result:)`, `deliverWithReturnAssistant`, `deliverWithSkonto`,
 `deliverWeroResult`) wraps its terminal section in
 `presentFraudWarningIfEnabled(result:extractionResult:completion:)`.

 Short-circuits when any of these is true (completion fires synchronously
 with the input result, delivery unchanged):
 - `GiniBankConfiguration.fraudWarningEnabled == false` (integrator gate)
 - backend's `ClientConfiguration.fraudSignalsEnabled` is `false` / `nil`
 - `FraudWarningIBANResolver` returns `nil` (no `.qrPrintedIbanMismatch`
   signal, or no printed-IBAN candidate to contrast against)

 Otherwise the warning presents as a large-detent bottom sheet with the
 resolved QR + printed IBANs; Cancel calls `giniCaptureDidCancelAnalysis` +
 resets `documentService`, Proceed applies the user's IBAN choice to the
 parked result via `ChosenIBANExtractions` (rewriting `iban`, dropping
 `bic` when the pick differs from the backend's) and invokes `completion`.
 */
extension GiniBankNetworkingScreenApiCoordinator: FraudWarningCoordinatorDelegate {

    func presentFraudWarningIfEnabled(result: AnalysisResult,
                                      extractionResult: ExtractionResult,
                                      completion: @escaping (AnalysisResult) -> Void) {
        /// Pre-routing gate already presented the warning for this flow —
        /// apply the saved IBAN pick here so the terminal delivery still
        /// rewrites `iban` + drops `bic`, then skip a second prompt.
        if fraudWarningConsumedForCurrentFlow {
            result.extractions = ChosenIBANExtractions.apply(result.extractions,
                                                             chosenIBAN: pendingFraudIBANChoice)
            completion(result)
            return
        }
        guard giniBankConfiguration.fraudWarningEnabled else {
            completion(result)
            return
        }
        let fraudSignalsEnabled = GiniBankUserDefaultsStorage.clientConfiguration?.fraudSignalsEnabled ?? false
        guard let content = FraudWarningIBANResolver.resolve(result: result,
                                                             extractionResult: extractionResult,
                                                             fraudSignalsEnabled: fraudSignalsEnabled) else {
            completion(result)
            return
        }
        /// Drop a second delivery that arrives while the first warning is still on screen; replacing the parked tuple would null the first coordinator's weak delegate and leave its buttons inert.
        guard fraudWarningPresentation == nil, fraudWarningPreRoutingPresentation == nil else { return }
        let coordinator = FraudWarningCoordinator(content: content,
                                                  delegate: self)
        fraudWarningPresentation = (coordinator: coordinator,
                                    result: result,
                                    completion: completion)
        presentFraudWarningSheet(coordinator: coordinator)
    }

    /**
     Pre-routing fraud warning gate. Runs before the Return Assistant / Skonto
     feature screen is shown so the user acknowledges the IBAN mismatch before
     interacting with downstream UI. Short-circuits to `proceed()` synchronously
     when the gate is off, the backend signal is absent, or the resolver returns
     no renderable content.

     The user's IBAN pick is parked on `pendingFraudIBANChoice` and
     `fraudWarningConsumedForCurrentFlow`, so the terminal
     `deliverWithReturnAssistant` / `deliverWithSkonto` can still rewrite
     `iban` + drop `bic` without re-presenting the warning.

     - Parameters:
       - extractionResult: raw extraction result that feeds both the resolver
         and the downstream feature screen.
       - proceed: closure to run after the user taps Proceed (or synchronously
         when the gate is suppressed). Not invoked on Cancel.
     */
    func presentFraudWarningBeforeFeatureFlow(extractionResult: ExtractionResult,
                                              proceed: @escaping () -> Void) {
        /// A prior gate on this routing attempt already surfaced the warning and
        /// parked the user's IBAN pick on `pendingFraudIBANChoice`. Skip a
        /// second prompt and run the downstream flow directly.
        if fraudWarningConsumedForCurrentFlow {
            proceed()
            return
        }
        guard giniBankConfiguration.fraudWarningEnabled else {
            proceed()
            return
        }
        let fraudSignalsEnabled = GiniBankUserDefaultsStorage.clientConfiguration?.fraudSignalsEnabled ?? false
        let analysisResult = Self.makeResolverInput(from: extractionResult)
        guard let content = FraudWarningIBANResolver.resolve(result: analysisResult,
                                                             extractionResult: extractionResult,
                                                             fraudSignalsEnabled: fraudSignalsEnabled) else {
            proceed()
            return
        }
        guard fraudWarningPresentation == nil, fraudWarningPreRoutingPresentation == nil else { return }
        let coordinator = FraudWarningCoordinator(content: content,
                                                  delegate: self)
        fraudWarningPreRoutingPresentation = (coordinator: coordinator,
                                              proceed: proceed)
        presentFraudWarningSheet(coordinator: coordinator)
    }

    // MARK: - FraudWarningCoordinatorDelegate

    func fraudWarningCoordinatorDidCancel(_: FraudWarningCoordinator) {
        if takeFraudWarningPresentation() != nil || takeFraudWarningPreRoutingPresentation() != nil {
            fraudWarningConsumedForCurrentFlow = false
            pendingFraudIBANChoice = nil
            screenAPINavigationController.dismiss(animated: true) { [weak self] in
                guard let self = self else { return }
                self.restorePresenterAccessibility()
                self.resultsDelegate?.giniCaptureDidCancelAnalysis()
                self.documentService.resetToInitialState()
            }
        }
    }

    func fraudWarningCoordinatorDidProceed(_ coordinator: FraudWarningCoordinator) {
        if let preRouting = takeFraudWarningPreRoutingPresentation() {
            fraudWarningConsumedForCurrentFlow = true
            pendingFraudIBANChoice = coordinator.viewModel.selectedIBAN?.iban
            screenAPINavigationController.dismiss(animated: true) { [weak self] in
                self?.restorePresenterAccessibility()
                preRouting.proceed()
            }
            return
        }
        guard let pending = takeFraudWarningPresentation() else { return }
        fraudWarningConsumedForCurrentFlow = true
        pending.result.extractions = ChosenIBANExtractions.apply(pending.result.extractions,
                                                                 chosenIBAN: coordinator.viewModel.selectedIBAN?.iban)
        screenAPINavigationController.dismiss(animated: true) { [weak self] in
            self?.restorePresenterAccessibility()
            pending.completion(pending.result)
        }
    }

    private func presentFraudWarningSheet(coordinator: FraudWarningCoordinator) {
        let hosting = coordinator.start()
        /// Large detent + manual `.present` — `presentAsBottomSheet(from:)` hardcodes medium.
        hosting.configureBottomSheet(shouldIncludeLargeDetent: true)
        screenAPINavigationController.present(hosting, animated: true) { [weak self] in
            self?.screenAPINavigationController.view.accessibilityElementsHidden = true
            hosting.view.accessibilityViewIsModal = true
            UIAccessibility.post(notification: .screenChanged, argument: hosting.view)
        }
    }

    private func restorePresenterAccessibility() {
        screenAPINavigationController.view.accessibilityElementsHidden = false
        UIAccessibility.post(notification: .screenChanged,
                             argument: screenAPINavigationController.view)
    }

    private func takeFraudWarningPresentation() -> (coordinator: FraudWarningCoordinator,
                                                    result: AnalysisResult,
                                                    completion: (AnalysisResult) -> Void)? {
        let presentation = fraudWarningPresentation
        fraudWarningPresentation = nil
        return presentation
    }

    private func takeFraudWarningPreRoutingPresentation() -> (coordinator: FraudWarningCoordinator,
                                                              proceed: () -> Void)? {
        let presentation = fraudWarningPreRoutingPresentation
        fraudWarningPreRoutingPresentation = nil
        return presentation
    }

    /**
     Builds a throwaway `AnalysisResult` that satisfies `FraudWarningIBANResolver`
     from the raw `ExtractionResult` before any feature-flow screen is shown.
     Only `extractions` and `candidates` are consulted by the resolver, so the
     other `AnalysisResult` fields can stay empty.
     */
    private static func makeResolverInput(from extractionResult: ExtractionResult) -> AnalysisResult {
        let extractions: [String: Extraction] = Dictionary(uniqueKeysWithValues: extractionResult.extractions.compactMap {
            guard let name = $0.name else { return nil }
            return (name, $0)
        })
        return AnalysisResult(extractions: extractions,
                              images: [],
                              candidates: extractionResult.candidates)
    }
}
