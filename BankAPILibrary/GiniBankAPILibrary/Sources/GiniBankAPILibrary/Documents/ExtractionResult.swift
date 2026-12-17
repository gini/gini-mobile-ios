//
//  ExtractionResult.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
/**
 * Data model for a document extraction result.
 */
@objcMembers
final public class ExtractionResult: NSObject {

    /**
     The specific extractions.
     */
    public let extractions: [Extraction]

    /**
     The line item compound extractions.
     */
    public var lineItems: [[Extraction]]?

    /**
     The Skonto information extractions.
     */
    public var skontoDiscounts: [[Extraction]]?

    /**
     The cross-border payment compound extractions.
     */
    public var crossBorderPayment: [[Extraction]]?

    /**
     Raw fraud signal groups used by the SDK's fraud-warning pipeline.
     Internal to Gini SDKs — never surfaced via `AnalysisResult`, never sent as feedback.
     */
    @nonobjc
    public internal(set) var fraudSignals: [[Extraction]]?

    /**
     The extraction candidates.
     */
    public let candidates: [String: [Extraction.Candidate]]

    public init(extractions: [Extraction],
                lineItems: [[Extraction]]? = nil,
                skontoDiscounts: [[Extraction]]? = nil,
                crossBorderPayment: [[Extraction]]? = nil,
                candidates: [String: [Extraction.Candidate]]) {
        self.extractions = extractions
        self.lineItems = lineItems
        self.skontoDiscounts = skontoDiscounts
        self.crossBorderPayment = crossBorderPayment
        self.candidates = candidates

        super.init()
    }

    convenience init(extractionsContainer: ExtractionsContainer) {

        self.init(extractions: extractionsContainer.extractions,
                  lineItems: extractionsContainer.compoundExtractions?.lineItems,
                  skontoDiscounts: extractionsContainer.compoundExtractions?.skontoDiscounts,
                  crossBorderPayment: extractionsContainer.compoundExtractions?.crossBorderPayment,
                  candidates: extractionsContainer.candidates)
        self.fraudSignals = extractionsContainer.fraudSignals
    }

#if DEBUG
    /**
     DEBUG-only seam for `UITestMockBackend` to attach `fraudSignals`
     without a full `ExtractionsContainer`.
     */
    public convenience init(extractions: [Extraction],
                            lineItems: [[Extraction]]? = nil,
                            skontoDiscounts: [[Extraction]]? = nil,
                            crossBorderPayment: [[Extraction]]? = nil,
                            candidates: [String: [Extraction.Candidate]],
                            fraudSignals: [[Extraction]]?) {
        self.init(extractions: extractions,
                  lineItems: lineItems,
                  skontoDiscounts: skontoDiscounts,
                  crossBorderPayment: crossBorderPayment,
                  candidates: candidates)
        self.fraudSignals = fraudSignals
    }
#endif
}
