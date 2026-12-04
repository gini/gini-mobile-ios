//
//  FraudWarningIBANResolverTests.swift
//  GiniBankSDKTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import UIKit
import Testing
@testable import GiniBankAPILibrary
import GiniCaptureSDK
@testable import GiniBankSDK

/**
 Covers `FraudWarningIBANResolver.resolve(result:extractionResult:fraudSignalsEnabled:)`
 — the suppression rules and the three-variant branching.
 */
@Suite("FraudWarningIBANResolver")
struct FraudWarningIBANResolverTests {

    /// Shared across the suite — same spaced ISO-formatted IBAN values the
    /// sibling fraud-test files already use (`FraudWarningViewModelTests`,
    /// `FraudWarningViewRenderingTests`, `ChosenIBANExtractionsTests`). The
    /// normalization-focused tests (`excludesQrIbanAcrossNormalization`,
    /// `dedupesByNormalizedFormPreservingFirstSeen`) keep their inline
    /// variants because those spellings are the test's subject.
    private static let qrIBAN = "PL12 1000 0111 0100 1000"
    private static let printedIBAN = "DE89 3704 0044 0532 0130 00"
    private static let secondPrintedIBAN = "DE02 1203 0000 0000 2020 51"
    private static let thirdPrintedIBAN = "GB29 NWBK 6016 1331 9268 19"

    // MARK: - Backend-flag gate

    @Test("returns nil when fraudSignalsEnabled is false")
    func returnsNilWhenFraudSignalsEnabledIsFalse() {
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: Self.qrIBAN)
        ])
        let result = Self.analysisResult(candidates: [Self.printedIBAN])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: false)

        #expect(warningContent == nil)
    }

    // MARK: - No triggering signal

    @Test("returns nil when the mapper produces no signals at all")
    func returnsNilWhenNoFraudSignals() {
        let extractionResult = Self.extractionResult(withFraudSignals: [])
        let result = Self.analysisResult(candidates: [Self.printedIBAN])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == nil)
    }

    // MARK: - QR signal unexplainable (no printed candidate survives)

    @Test("returns nil when QR signal present but the printed-IBAN filter empties the candidate list")
    func returnsNilWhenPrintedCandidateFilterEmpty() {
        let qrIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban)
        ])
        // Only candidate equals the QR IBAN → filter drops it, nothing left to contrast against.
        let result = Self.analysisResult(candidates: [qrIban])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == nil)
    }

    @Test("returns nil for the QR fixture where the only printed candidate equals the QR IBAN")
    func returnsNilForQRFixtureWithoutDifferentPrintedIBAN() throws {
        /// Wire-shape twin of `returnsNilWhenPrintedCandidateFilterEmpty`:
        /// drives the resolver with the raw backend JSON instead of a hand-built
        /// `ExtractionResult`, so the Charles-based manual case lands as an
        /// automated regression. The fixture carries one printed IBAN candidate
        /// equal to the QR IBAN plus three empty strings — the filter drops
        /// every entry and the resolver must suppress the warning.
        let extractionResult = try ExtractionResultFixture.load(named: "extractionsContainerQRMismatchSameIBAN")
        let extractionsByName: [String: Extraction] = Dictionary(uniqueKeysWithValues: extractionResult.extractions.compactMap {
            guard let name = $0.name else { return nil }
            return (name, $0)
        })

        /// Shape guards: if the fixture ever regresses (smart quotes, missing
        /// key, wrong encoding) we want the failure to name the broken field
        /// rather than surfacing as a nil resolver output.
        let qrIban = "DE90500105176876895443"
        #expect(extractionsByName["iban"]?.value == qrIban,
                "fixture should expose the QR IBAN as the primary iban extraction")
        #expect(extractionsByName["paymentState"]?.value == "ToBePaid",
                "fixture should decode paymentState so routing reaches the fraud resolver")
        #expect(extractionsByName["docType"]?.value == "PaymentQRCode",
                "fixture should decode as a QR-code document")
        #expect(extractionResult.candidates["ibans"]?.count == 4,
                "fixture should carry all four printed-IBAN candidates")
        #expect(extractionResult.fraudSignals?.count == 1,
                "fixture should decode exactly one fraudSignals group")
        let signalCode = extractionResult.fraudSignals?.first?.first { $0.name == "signalCode" }?.value
        #expect(signalCode == "QR_PRINTED_IBAN_MISMATCH",
                "fixture's fraud signal should be QR_PRINTED_IBAN_MISMATCH")

        let analysisResult = AnalysisResult(extractions: extractionsByName,
                                            images: [],
                                            candidates: extractionResult.candidates)

        let warningContent = FraudWarningIBANResolver.resolve(result: analysisResult,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == nil)
    }

    // MARK: - QR vs Printed happy path

    @Test("returns .qrPrinted when only the QR signal fires and a printed IBAN survives")
    func returnsQrPrintedWhenAllConditionsMet() {
        let qrIban = Self.qrIBAN
        let printedIban = Self.printedIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban)
        ])
        let result = Self.analysisResult(candidates: [qrIban, printedIban])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: qrIban, printedIBANs: [printedIban]))
    }

    @Test("returns .qrPrinted carrying every printed-IBAN survivor in document order")
    func returnsQrPrintedWithAllPrintedSurvivors() {
        /// PP-4137: the `/extractions.ibans.candidates` bucket may carry
        /// multiple printed IBANs. All of them must reach the resolved
        /// content (the fraud warning screen and the IBAN selection sheet
        /// both display N rows), ordered as the backend returned them.
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: Self.qrIBAN)
        ])
        let result = Self.analysisResult(candidates: [Self.qrIBAN,
                                                      Self.printedIBAN,
                                                      Self.secondPrintedIBAN,
                                                      Self.thirdPrintedIBAN])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: Self.qrIBAN,
                                             printedIBANs: [Self.printedIBAN,
                                                            Self.secondPrintedIBAN,
                                                            Self.thirdPrintedIBAN]))
    }

    @Test("returns .combined carrying every printed-IBAN survivor in document order")
    func returnsCombinedWithAllPrintedSurvivors() {
        /// PP-4137 combined-variant twin: both fraud signals fire, the
        /// candidate bucket has N printed IBANs, and every survivor must
        /// reach the resolved content so the sender-card variant lists
        /// them all.
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: Self.qrIBAN),
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH", iban: Self.qrIBAN, creditorCountry: "DE")
        ])
        let result = Self.analysisResult(candidates: [Self.qrIBAN,
                                                      Self.printedIBAN,
                                                      Self.secondPrintedIBAN],
                                         paymentRecipient: "Elektro Brandt GmbH")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .combined(senderName: "Elektro Brandt GmbH",
                                            senderCountry: "DE",
                                            qrIBAN: Self.qrIBAN,
                                            printedIBANs: [Self.printedIBAN,
                                                           Self.secondPrintedIBAN]))
    }

    @Test("degrades to .country when QR signal fires without a printed survivor and the country signal supplies sender + country")
    func degradesToCountryWhenPrintedEmptiedButCountrySignalFires() {
        /// Covers the switch's `(_, _, countryIBAN?, senderCountry?)` arm
        /// entering via `qrSignal` present + `hasPrintedIBANs == false`:
        /// the `.qrPrinted` / `.combined` branches fall through because the
        /// printed-IBAN filter emptied, so a parallel country signal with a
        /// creditorCountry should still render the country-only variant.
        let qrIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban),
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH", iban: qrIban, creditorCountry: "DE")
        ])
        /// Single candidate equals the QR IBAN → filter drops it, no survivor.
        let result = Self.analysisResult(candidates: [qrIban],
                                         paymentRecipient: "Elektro Brandt GmbH")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .country(senderName: "Elektro Brandt GmbH",
                                           senderCountry: "DE",
                                           iban: qrIban))
    }

    @Test("resolves QR-printed IBAN via the \"ibans\" fallback key when the \"iban\" extraction is entirely absent")
    func fallsBackToIbansKeyWhenIBANExtractionIsAbsent() {
        /// Exercises the short-circuit at the root of
        /// `result.extractions["iban"]?.candidates ?? "ibans"` in
        /// `printedIBANs(from:excluding:)`: when there is no `"iban"`
        /// extraction at all, the optional chain returns nil at its root
        /// and the fallback key `"ibans"` locates the candidate bucket.
        /// The sibling `fallsBackToIbansKeyWhenExtractionLacksCandidatesPointer`
        /// covers the mid-chain branch (extraction present, `candidates`
        /// field nil); this test covers the root-nil branch.
        let qrIban = Self.qrIBAN
        let printedIban = Self.printedIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban)
        ])
        let candidateObjects = [Extraction.Candidate(box: nil,
                                                     entity: "iban",
                                                     value: printedIban)]
        let result = AnalysisResult(extractions: [:],
                                    images: [],
                                    candidates: ["ibans": candidateObjects])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: qrIban, printedIBANs: [printedIban]))
    }

    @Test("returns nil when QR signal fires against an empty candidates dict (no \"ibans\" bucket)")
    func returnsNilWhenCandidatesDictMissingIBANsBucket() {
        /// Exercises `result.candidates[key] ?? []` in `printedIBANs(from:excluding:)`:
        /// the extraction's `candidates` pointer resolves but the top-level
        /// candidates dict has no bucket for it, so the helper falls back to
        /// `[]` and the resolver suppresses the warning.
        let qrIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban)
        ])
        let ibanExtraction = Extraction(box: nil,
                                        candidates: "ibans",
                                        entity: "iban",
                                        value: qrIban,
                                        name: "iban")
        let result = AnalysisResult(extractions: ["iban": ibanExtraction],
                                    images: [],
                                    candidates: [:])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == nil)
    }

    // MARK: - Country-only variant

    @Test("returns .country when only the country signal fires with sender + country")
    func returnsCountryWhenOnlyCountrySignalWithSender() {
        let countryIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH",
                             iban: countryIban,
                             creditorCountry: "DE")
        ])
        let result = Self.analysisResult(candidates: [Self.printedIBAN],
                                         paymentRecipient: "Elektro Brandt GmbH")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .country(senderName: "Elektro Brandt GmbH",
                                           senderCountry: "DE",
                                           iban: countryIban))
    }

    @Test("returns .country with senderName nil when paymentRecipient is missing")
    func returnsCountryWithNilSenderWhenRecipientMissing() {
        let countryIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH",
                             iban: countryIban,
                             creditorCountry: "DE")
        ])
        let result = Self.analysisResult(candidates: [Self.printedIBAN],
                                         paymentRecipient: nil)

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .country(senderName: nil, senderCountry: "DE", iban: countryIban))
    }

    @Test("returns .country with senderName nil when paymentRecipient is whitespace-only")
    func returnsCountryWithNilSenderWhenRecipientWhitespaceOnly() {
        let countryIban = Self.qrIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH",
                             iban: countryIban,
                             creditorCountry: "DE")
        ])
        let result = Self.analysisResult(candidates: [Self.printedIBAN],
                                         paymentRecipient: "   \n")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .country(senderName: nil, senderCountry: "DE", iban: countryIban))
    }

    @Test("returns nil when only country signal fires but creditorCountry is missing")
    func returnsNilWhenCountrySignalHasNoCreditorCountry() {
        /// The mapper drops `.ibanCountryMismatch` entries without `creditorCountry`, so
        /// upstream we see no signal at all → nothing to show.
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH",
                             iban: Self.qrIBAN,
                             creditorCountry: nil)
        ])
        let result = Self.analysisResult(candidates: [Self.printedIBAN])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == nil)
    }

    // MARK: - Combined variant

    @Test("returns .combined when both signals fire with a printed survivor")
    func returnsCombinedWhenBothSignalsFire() {
        let qrIban = Self.qrIBAN
        let printedIban = Self.printedIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban),
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH", iban: qrIban, creditorCountry: "DE")
        ])
        let result = Self.analysisResult(candidates: [qrIban, printedIban],
                                         paymentRecipient: "Elektro Brandt GmbH")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .combined(senderName: "Elektro Brandt GmbH",
                                            senderCountry: "DE",
                                            qrIBAN: qrIban,
                                            printedIBANs: [printedIban]))
    }

    @Test("degrades to .qrPrinted when both signals fire but creditorCountry is missing")
    func degradesToQrPrintedWhenCountryCreditorMissing() {
        let qrIban = Self.qrIBAN
        let printedIban = Self.printedIBAN
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH", iban: qrIban),
            Self.signalGroup(code: "IBAN_COUNTRY_MISMATCH", iban: qrIban, creditorCountry: nil)
        ])
        let result = Self.analysisResult(candidates: [qrIban, printedIban],
                                         paymentRecipient: "Elektro Brandt GmbH")

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: qrIban, printedIBANs: [printedIban]))
    }

    // MARK: - Printed-IBAN filter details

    @Test("excludes the QR IBAN even when whitespace and casing differ")
    func excludesQrIbanAcrossNormalization() {
        // QR signal carries the IBAN in spaced form; a candidate shows the same IBAN in
        // compact lowercase — both normalize equal, so the candidate must be dropped.
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH",
                             iban: Self.qrIBAN)
        ])
        let result = Self.analysisResult(candidates: [
            "pl121000011101001000",
            Self.printedIBAN
        ])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: Self.qrIBAN,
                                             printedIBANs: [Self.printedIBAN]))
    }

    @Test("dedupes by normalized form and returns the first-seen survivor")
    func dedupesByNormalizedFormPreservingFirstSeen() {
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH",
                             iban: Self.qrIBAN)
        ])
        let result = Self.analysisResult(candidates: [
            Self.printedIBAN,         // first-seen wins
            "de89 3704 0044 0532 0130 00",         // dupe (case) — dropped
            "DE8937040044053201 3000"              // dupe (whitespace) — dropped
        ])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: Self.qrIBAN,
                                             printedIBANs: [Self.printedIBAN]))
    }

    @Test("skips empty and whitespace-only candidate values")
    func skipsEmptyAndWhitespaceOnlyCandidateValues() {
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH",
                             iban: Self.qrIBAN)
        ])
        let result = Self.analysisResult(candidates: [
            "",                                      // empty → skip
            "   ",                                   // whitespace-only → skip
            Self.printedIBAN
        ])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: Self.qrIBAN,
                                             printedIBANs: [Self.printedIBAN]))
    }

    @Test("falls back to the \"ibans\" candidate-dict key when extractions[iban].candidates is nil")
    func fallsBackToIbansKeyWhenExtractionLacksCandidatesPointer() {
        let extractionResult = Self.extractionResult(withFraudSignals: [
            Self.signalGroup(code: "QR_PRINTED_IBAN_MISMATCH",
                             iban: Self.qrIBAN)
        ])
        // IBAN extraction has `candidates: nil` (no explicit key), but the top-level
        // candidate dict still has an "ibans" bucket — resolver must find it via the
        // fallback key.
        let result = Self.analysisResult(candidateKey: nil,
                                         candidates: [Self.printedIBAN])

        let warningContent = FraudWarningIBANResolver.resolve(result: result,
                                                              extractionResult: extractionResult,
                                                              fraudSignalsEnabled: true)

        #expect(warningContent == .qrPrinted(qrIBAN: Self.qrIBAN,
                                             printedIBANs: [Self.printedIBAN]))
    }

    // MARK: - FraudWarningContent.shouldPresentIBANPicker

    @Test("shouldPresentIBANPicker is true for qrPrinted")
    func shouldPresentIBANPickerTrueForQrPrinted() {
        let content = FraudWarningContent.qrPrinted(qrIBAN: "PL12", printedIBANs: ["DE89"])

        #expect(content.shouldPresentIBANPicker == true)
    }

    @Test("shouldPresentIBANPicker is true for combined")
    func shouldPresentIBANPickerTrueForCombined() {
        let content = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                   senderCountry: "DE",
                                                   qrIBAN: "PL12",
                                                   printedIBANs: ["DE89"])

        #expect(content.shouldPresentIBANPicker == true)
    }

    @Test("shouldPresentIBANPicker is false for country")
    func shouldPresentIBANPickerFalseForCountry() {
        let content = FraudWarningContent.country(senderName: nil,
                                                  senderCountry: "DE",
                                                  iban: "PL12")

        #expect(content.shouldPresentIBANPicker == false)
    }

    // MARK: - FraudWarningContent.pickerIBANs

    @Test("pickerIBANs exposes the QR IBAN plus printed-IBAN list for qrPrinted")
    func pickerIBANsExposedForQrPrinted() {
        let content = FraudWarningContent.qrPrinted(qrIBAN: "PL12", printedIBANs: ["DE89"])

        #expect(content.pickerIBANs?.qrIBAN == "PL12")
        #expect(content.pickerIBANs?.printedIBANs == ["DE89"])
    }

    @Test("pickerIBANs exposes the QR IBAN plus printed-IBAN list for combined")
    func pickerIBANsExposedForCombined() {
        let content = FraudWarningContent.combined(senderName: nil,
                                                   senderCountry: "DE",
                                                   qrIBAN: "PL12",
                                                   printedIBANs: ["DE89"])

        #expect(content.pickerIBANs?.qrIBAN == "PL12")
        #expect(content.pickerIBANs?.printedIBANs == ["DE89"])
    }

    @Test("pickerIBANs is nil for country")
    func pickerIBANsNilForCountry() {
        let content = FraudWarningContent.country(senderName: nil,
                                                  senderCountry: "DE",
                                                  iban: "PL12")

        #expect(content.pickerIBANs == nil)
    }

    @Test("pickerIBANs preserves the full printed-IBAN list from a .qrPrinted value")
    func pickerIBANsPreservesListFromQrPrinted() {
        /// Separate hit on the multi-element destructure arm — the sibling
        /// `pickerIBANsExposedForQrPrinted` test uses a single-element array,
        /// so the pattern-match path for a longer array needs its own case.
        let content = FraudWarningContent.qrPrinted(qrIBAN: Self.qrIBAN,
                                                    printedIBANs: [Self.printedIBAN,
                                                                   Self.secondPrintedIBAN,
                                                                   Self.thirdPrintedIBAN])

        #expect(content.pickerIBANs?.printedIBANs.count == 3)
        #expect(content.pickerIBANs?.printedIBANs.first == Self.printedIBAN)
        #expect(content.pickerIBANs?.printedIBANs.last == Self.thirdPrintedIBAN)
    }

    @Test("qrPrinted and combined values with the same payload never compare equal (Equatable cross-case path)")
    func qrPrintedNotEqualToCombinedWithSamePayload() {
        /// Exercises `FraudWarningContent`'s synthesized `==` on cross-case
        /// comparisons: every `#expect(warningContent == .qrPrinted(...))` elsewhere
        /// only hits same-case paths, leaving the case-discriminator branch
        /// of the generated Equatable implementation untested.
        let qrIBAN = Self.qrIBAN
        let printedIBAN = Self.printedIBAN
        let qrPrinted = FraudWarningContent.qrPrinted(qrIBAN: qrIBAN,
                                                      printedIBANs: [printedIBAN])
        let combined = FraudWarningContent.combined(senderName: nil,
                                                    senderCountry: "DE",
                                                    qrIBAN: qrIBAN,
                                                    printedIBANs: [printedIBAN])

        #expect(qrPrinted != combined)
        #expect(combined != qrPrinted)
    }

    @Test("qrPrinted and country values never compare equal")
    func qrPrintedNotEqualToCountry() {
        /// Second cross-case comparison for the synthesized `==` — pairs the
        /// multi-printed-IBAN variant against the single-IBAN country variant.
        let qrPrinted = FraudWarningContent.qrPrinted(qrIBAN: "PL12",
                                                      printedIBANs: ["DE89"])
        let country = FraudWarningContent.country(senderName: nil,
                                                  senderCountry: "DE",
                                                  iban: "PL12")

        #expect(qrPrinted != country)
    }

    @Test("combined and country values never compare equal")
    func combinedNotEqualToCountry() {
        /// Third cross-case comparison for the synthesized `==` — closes the
        /// combinatorial gap `.combined` → `.country` so every pair of cases
        /// has at least one explicit inequality hit.
        let combined = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                    senderCountry: "DE",
                                                    qrIBAN: "PL12",
                                                    printedIBANs: ["DE89"])
        let country = FraudWarningContent.country(senderName: "Elektro Brandt GmbH",
                                                  senderCountry: "DE",
                                                  iban: "PL12")

        #expect(combined != country)
    }

    @Test("pickerIBANs preserves the full printed-IBAN list from a .combined value")
    func pickerIBANsPreservesListFromCombined() {
        /// Parallel to `pickerIBANsPreservesListFromQrPrinted` — exercises
        /// the `.combined` destructure arm with a multi-element array.
        let content = FraudWarningContent.combined(senderName: "Elektro Brandt GmbH",
                                                   senderCountry: "DE",
                                                   qrIBAN: Self.qrIBAN,
                                                   printedIBANs: [Self.printedIBAN,
                                                                  Self.secondPrintedIBAN])

        #expect(content.pickerIBANs?.printedIBANs.count == 2)
        #expect(content.pickerIBANs?.printedIBANs.first == Self.printedIBAN)
        #expect(content.pickerIBANs?.printedIBANs.last == Self.secondPrintedIBAN)
    }

    // MARK: - FraudWarningContent.hintCountryCode

    @Test("hintCountryCode returns the prefix when it differs from the sender country")
    func hintCountryCodeReturnsPrefixWhenDifferent() {
        #expect(FraudWarningContent.hintCountryCode(for: Self.qrIBAN,
                                                    senderCountry: "DE") == "PL")
    }

    @Test("hintCountryCode returns nil when the prefix matches the sender country")
    func hintCountryCodeNilWhenMatchesSender() {
        #expect(FraudWarningContent.hintCountryCode(for: "de89 3704 0044 0532 0130 00",
                                                    senderCountry: "DE") == nil)
    }

    @Test("hintCountryCode returns nil for IBANs shorter than two characters")
    func hintCountryCodeNilForShortIBAN() {
        #expect(FraudWarningContent.hintCountryCode(for: "D", senderCountry: "DE") == nil)
    }

    @Test("hintCountryCode returns nil when the prefix is not two letters")
    func hintCountryCodeNilForNonLetterPrefix() {
        #expect(FraudWarningContent.hintCountryCode(for: "12 3704 0044",
                                                    senderCountry: "DE") == nil)
    }

    // MARK: - FraudCountryName.displayCountry

    @Test("display returns the localized country name for a known code")
    func displayReturnsLocalizedNameForKnownCode() {
        let name = FraudCountryName.displayCountry(code: "DE", in: Locale(identifier: "en"))

        #expect(name == "Germany")
    }

    @Test("display uppercases a lowercase input before resolving the region")
    func displayUppercasesLowercaseInput() {
        let name = FraudCountryName.displayCountry(code: "de", in: Locale(identifier: "en"))

        #expect(name == "Germany")
    }

    @Test("display falls back to the raw code when the locale returns an empty name")
    func displayFallsBackWhenLocaleReturnsEmpty() {
        let name = FraudCountryName.displayCountry(code: "", in: Locale(identifier: "en"))

        #expect(name == "")
    }

    // MARK: - FraudWarningContent.countryHint

    @Test("countryHint returns a localized hint when the IBAN country differs from the sender country")
    func countryHintReturnsLocalizedHintWhenDifferent() {
        /// Non-nil path: `hintCountryCode` yields `PL`, `displayCountry`
        /// resolves it, and the formatted string carries the country name.
        let hint = FraudWarningContent.countryHint(for: Self.qrIBAN,
                                                   senderCountry: "DE",
                                                   locale: Locale(identifier: "en"))

        #expect(hint != nil)
        /// Loose check — the localized template may insert the name anywhere,
        /// but the country name itself has to be in the hint.
        #expect(hint?.contains("Poland") == true)
    }

    @Test("countryHint returns nil when the IBAN country matches the sender country")
    func countryHintNilWhenMatchesSender() {
        /// Nil path: `hintCountryCode` returns nil, so the function
        /// short-circuits before building the localized string.
        let hint = FraudWarningContent.countryHint(for: Self.printedIBAN,
                                                   senderCountry: "DE",
                                                   locale: Locale(identifier: "en"))

        #expect(hint == nil)
    }

    @Test("countryHint returns nil for IBANs whose prefix is not two letters")
    func countryHintNilForNonLetterPrefix() {
        /// Second nil-path hit via the `allSatisfy letter` guard in
        /// `hintCountryCode`, keeping `countryHint`'s nil branch covered
        /// independently of the sender-country match case.
        let hint = FraudWarningContent.countryHint(for: "12 3704 0044",
                                                   senderCountry: "DE",
                                                   locale: Locale(identifier: "en"))

        #expect(hint == nil)
    }

    // MARK: - Fixture helpers

    private static func signalGroup(code: String,
                                    iban: String,
                                    creditorCountry: String? = nil) -> [Extraction] {
        var group = [
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: code, name: "signalCode"),
            Extraction(box: nil, candidates: nil, entity: "text",
                       value: "CHECK", name: "severity"),
            Extraction(box: nil, candidates: nil, entity: "iban",
                       value: iban, name: "iban")
        ]
        if let creditorCountry {
            group.append(Extraction(box: nil, candidates: nil, entity: "text",
                                    value: creditorCountry, name: "creditorCountry"))
        }
        return group
    }

    private static func extractionResult(withFraudSignals signals: [[Extraction]]) -> ExtractionResult {
        let result = ExtractionResult(extractions: [], candidates: [:])
        result.fraudSignals = signals.isEmpty ? nil : signals
        return result
    }

    /**
     Builds an `AnalysisResult` with a single `"iban"` extraction whose
     `.candidates` key routes to a top-level `"ibans"` bucket containing the
     given string values. Optionally adds a `paymentRecipient` extraction.
     */
    private static func analysisResult(candidateKey: String? = "ibans",
                                       candidates: [String],
                                       paymentRecipient: String? = nil) -> AnalysisResult {
        let ibanExtraction = Extraction(box: nil,
                                        candidates: candidateKey,
                                        entity: "iban",
                                        value: candidates.first ?? "",
                                        name: "iban")
        var extractions: [String: Extraction] = ["iban": ibanExtraction]
        if let paymentRecipient {
            extractions["paymentRecipient"] = Extraction(box: nil,
                                                         candidates: nil,
                                                         entity: "text",
                                                         value: paymentRecipient,
                                                         name: "paymentRecipient")
        }
        let candidateObjects = candidates.map {
            Extraction.Candidate(box: nil, entity: "iban", value: $0)
        }
        return AnalysisResult(extractions: extractions,
                              images: [],
                              candidates: ["ibans": candidateObjects])
    }
}
