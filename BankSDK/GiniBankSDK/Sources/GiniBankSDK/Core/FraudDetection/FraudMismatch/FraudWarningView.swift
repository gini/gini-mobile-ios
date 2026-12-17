//
//  FraudWarningView.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit
import GiniUtilites

/**
 Fraud warning screen body.

 Renders, from top to bottom: a warning icon, the title + subtitle, the
 "How do I protect myself?" expandable, the mismatch middle section
 (QR + printed IBAN rows, sender + country rows, or the combined
 variant), and the Cancel / Proceed button stack. Content values and
 expand state come from the owning `FraudWarningViewModel`; button taps
 bubble up as closures the composition root wires.

 Buttons route through `GiniBankConfiguration.shared.primaryButtonConfiguration`
 / `secondaryButtonConfiguration` so integrator overrides flow through
 to this screen too. `GiniOptionRow` rows resolve their colors from
 `GiniColorScheme` via `UIColor.giniBankColorScheme()`.
 */
struct FraudWarningView: View {

    @ObservedObject var viewModel: FraudWarningViewModel

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var onCancel: () -> Void
    var onProceed: () -> Void

    var body: some View {
        let scheme = UIColor.giniBankColorScheme()
        let expandableVM = makeExpandableViewModel(scheme: scheme)
        return Group {
            if verticalSizeClass == .compact {
                // Landscape: everything scrolls together. When content overflows
                // the sheet, the user scrolls down to reveal the buttons rather
                // than having them pinned on top of the content.
                ScrollView {
                    VStack(spacing: Constants.majorSectionSpacing) {
                        scrollContent(scheme: scheme, expandableVM: expandableVM)
                        buttonStack
                    }
                    .padding(.horizontal, Constants.outerPadding)
                    .padding(.top, Constants.topPadding)
                    .padding(.bottom, Constants.outerPadding)
                }
            } else {
                // Portrait: content scrolls, buttons pin to the bottom so the
                // primary action stays reachable without scrolling.
                VStack(spacing: 0) {
                    ScrollView {
                        scrollContent(scheme: scheme, expandableVM: expandableVM)
                            .padding(.horizontal, Constants.outerPadding)
                            .padding(.top, Constants.topPadding)
                            .padding(.bottom, Constants.outerPadding)
                    }
                    buttonStack
                        .padding(.horizontal, Constants.outerPadding)
                        .padding(.bottom, Constants.outerPadding)
                }
            }
        }
    }

    private func scrollContent(scheme: GiniColorScheme,
                               expandableVM: GiniExpandableInfoViewModel) -> some View {
        VStack(spacing: Constants.majorSectionSpacing) {
            VStack(spacing: Constants.topBlockSpacing) {
                warningIcon
                titleAndSubtitle(scheme: scheme)
                protectMyselfExpandable(scheme: scheme, expandableVM: expandableVM)
            }
            middleSection(scheme: scheme)
        }
    }

    private var warningIcon: some View {
        Image(uiImage: GiniImages.fraudWarning.image
              ?? UIImage(systemName: "exclamationmark.triangle.fill")
              ?? UIImage())
            .resizable()
            .scaledToFit()
            .frame(width: Constants.iconBackgroundSize,
                   height: Constants.iconBackgroundSize)
    }

    private func titleAndSubtitle(scheme: GiniColorScheme) -> some View {
        VStack(spacing: Constants.titleToSubtitleSpacing) {
            Text(viewModel.title)
                .font(Font(giniFont: FraudWarningFonts.font(.title2Bold)))
                .multilineTextAlignment(.center)
                .foregroundStyle(scheme.text.primary.swiftUIColor())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(FraudWarningAccessibilityIdentifier.title.rawValue)

            Text(viewModel.body)
                .font(Font(giniFont: FraudWarningFonts.font(.callout)))
                .foregroundStyle(scheme.text.secondary.swiftUIColor())
                .multilineTextAlignment(.center)
                .accessibilityIdentifier(FraudWarningAccessibilityIdentifier.body.rawValue)
        }
    }

    private func protectMyselfExpandable(scheme: GiniColorScheme,
                                         expandableVM: GiniExpandableInfoViewModel) -> some View {
        GiniExpandableInfoView(viewModel: expandableVM,
                               isExpanded: $viewModel.isExpandedProtectMyself) {
            Text(viewModel.protectBody)
                .font(Font(giniFont: FraudWarningFonts.font(.footnote)))
                .foregroundStyle(scheme.text.secondary.swiftUIColor())
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier(FraudWarningAccessibilityIdentifier.protectMyselfExpandable.rawValue)
        .clipShape(RoundedRectangle(cornerRadius: Constants.expandableCornerRadius, style: .continuous))
    }

    private func makeExpandableViewModel(scheme: GiniColorScheme) -> GiniExpandableInfoViewModel {
        GiniExpandableInfoViewModel(icon: GiniImages.shield.image
                                        ?? UIImage(systemName: "shield.fill")
                                        ?? UIImage(),
                                    iconTint: scheme.text.accent,
                                    chevronIcon: GiniImages.chevronDownThin.image
                                                 ?? UIImage(systemName: "chevron.down")
                                                 ?? UIImage(),
                                    title: viewModel.protectTitle,
                                    backgroundColor: scheme.message.backgroundInfo,
                                    colorScheme: scheme,
                                    titleFont: FraudWarningFonts.font(.subheadline),
                                    expandedAccessibilityValue: viewModel.protectExpandedA11yValue,
                                    collapsedAccessibilityValue: viewModel.protectCollapsedA11yValue)
    }

    @ViewBuilder
    private func middleSection(scheme: GiniColorScheme) -> some View {
        switch viewModel.content {
        case let .qrPrinted(qrIBAN, printedIBANs):
            qrPrintedSection(qrIBAN: qrIBAN, printedIBANs: printedIBANs, scheme: scheme)
        case let .country(senderName, senderCountry, iban):
            countrySection(senderName: senderName,
                           senderCountry: senderCountry,
                           iban: iban,
                           scheme: scheme)
        case let .combined(senderName, senderCountry, qrIBAN, printedIBANs):
            combinedSection(senderName: senderName,
                            senderCountry: senderCountry,
                            qrIBAN: qrIBAN, printedIBANs: printedIBANs,
                            scheme: scheme)
        }
    }

    private func qrPrintedSection(qrIBAN: String,
                                  printedIBANs: [String],
                                  scheme: GiniColorScheme) -> some View {
        VStack(alignment: .leading, spacing: Constants.headerToRowsCardSpacing) {
            detectedIBANsHeader(scheme: scheme)

            VStack(alignment: .leading, spacing: 0) {
                GiniOptionRow(title: viewModel.qrRowLabel,
                              content: qrIBAN,
                              spellsOutContent: true,
                              variant: .informational,
                              giniColorScheme: scheme,
                              contentPadding: Constants.flushRowPadding)
                ForEach(Array(printedIBANs.enumerated()), id: \.offset) { _, printedIBAN in
                    Divider()
                    GiniOptionRow(title: viewModel.printedRowLabel,
                                  content: printedIBAN,
                                  spellsOutContent: true,
                                  variant: .informational,
                                  giniColorScheme: scheme,
                                  contentPadding: Constants.flushRowPadding)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func countrySection(senderName: String?,
                                senderCountry: String,
                                iban: String,
                                scheme: GiniColorScheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            senderOptionRow(senderName: senderName,
                            senderCountry: senderCountry,
                            scheme: scheme,
                            contentPadding: Constants.firstFlushRowPadding)
            Divider()
            GiniOptionRow(title: viewModel.documentRowLabel,
                          content: iban,
                          spellsOutContent: true,
                          footer: viewModel.countryHint(for: iban, senderCountry: senderCountry),
                          variant: .informational,
                          giniColorScheme: scheme,
                          contentPadding: Constants.lastFlushRowPadding)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func combinedSection(senderName: String?,
                                 senderCountry: String,
                                 qrIBAN: String,
                                 printedIBANs: [String],
                                 scheme: GiniColorScheme) -> some View {
        VStack(alignment: .leading, spacing: Constants.senderToSectionHeaderSpacing) {
            senderCard(senderName: senderName,
                       senderCountry: senderCountry,
                       scheme: scheme)

            VStack(alignment: .leading, spacing: Constants.sectionHeaderToRowsSpacing) {
                detectedIBANsHeader(scheme: scheme)

                VStack(alignment: .leading, spacing: 0) {
                    GiniOptionRow(title: viewModel.qrRowLabel,
                                  content: qrIBAN,
                                  spellsOutContent: true,
                                  footer: viewModel.countryHint(for: qrIBAN, senderCountry: senderCountry),
                                  variant: .informational,
                                  giniColorScheme: scheme,
                                  contentPadding: Constants.firstFlushRowPadding)
                    ForEach(Array(printedIBANs.enumerated()), id: \.offset) { _, printedIBAN in
                        Divider()
                        GiniOptionRow(title: viewModel.printedRowLabel,
                                      content: printedIBAN,
                                      spellsOutContent: true,
                                      footer: viewModel.countryHint(for: printedIBAN, senderCountry: senderCountry),
                                      variant: .informational,
                                      giniColorScheme: scheme,
                                      contentPadding: Constants.flushRowPadding)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detectedIBANsHeader(scheme: GiniColorScheme) -> some View {
        Text(viewModel.ibansHeader)
            .font(Font(giniFont: FraudWarningFonts.font(.body)).weight(.bold))
            .foregroundStyle(scheme.text.primary.swiftUIColor())
            .accessibilityAddTraits(.isHeader)
    }

    private func senderOptionRow(senderName: String?,
                                 senderCountry: String,
                                 scheme: GiniColorScheme,
                                 contentPadding: EdgeInsets) -> some View {
        GiniOptionRow(title: viewModel.senderLabel,
                      content: viewModel.senderContent(senderName: senderName,
                                                      senderCountry: senderCountry),
                      variant: .informational,
                      giniColorScheme: scheme,
                      contentPadding: contentPadding)
    }

    private func senderCard(senderName: String?,
                            senderCountry: String,
                            scheme: GiniColorScheme) -> some View {
        GiniOptionRow(title: viewModel.senderLabel,
                      content: viewModel.senderContent(senderName: senderName,
                                                      senderCountry: senderCountry),
                      variant: .informational,
                      giniColorScheme: scheme,
                      background: scheme.placeholder.background)
    }

    /**
     Cancel + Proceed share a row whenever the environment reports enough
     horizontal room — iPhone landscape (compact vertical) and iPad in any
     orientation (regular horizontal). In narrow trait collections — iPhone
     portrait and iPad Split View / Slide Over — the pair stacks vertically
     so each CTA keeps a tappable width.
     */
    private var buttonStack: some View {
        let useHorizontal = Self.buttonsUseHorizontalAxis(horizontal: horizontalSizeClass,
                                                          vertical: verticalSizeClass)
        let layout: AnyLayout = useHorizontal
            ? AnyLayout(HStackLayout(spacing: Constants.buttonSpacing))
            : AnyLayout(VStackLayout(spacing: Constants.buttonSpacing))
        /// `fixedSize(vertical:)` sizes the row to its tallest label, and
        /// `ctaLabel`'s `maxHeight: .infinity` lets the shorter button fill
        /// that height, so a wrapped Cancel next to a one-line Proceed keeps
        /// both buttons equally tall at accessibility sizes.
        return layout {
            cancelButton
            proceedButton
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /**
     Picks the Cancel/Proceed axis from the view's size-class environment.
     Pure so `FraudWarningViewRenderingTests` can pin every trait-collection
     permutation without hosting the view.
     */
    static func buttonsUseHorizontalAxis(horizontal: UserInterfaceSizeClass?,
                                         vertical: UserInterfaceSizeClass?) -> Bool {
        vertical == .compact || horizontal == .regular
    }

    /**
     "Cancel transfer" is wired to `primaryButtonConfiguration` on purpose —
     fraud prevention nudges the user toward cancelling, so the filled
     brand button carries the safer action. The outlined
     `secondaryButtonConfiguration` goes to "Proceed anyway" so the
     riskier action reads as subordinate. Do not swap these without a
     product sign-off; a well-meaning "fix" to match the SDK's generic
     Primary = forward / Secondary = cancel convention would invert the
     entire fraud-prevention UX intent.
     */
    private var cancelButton: some View {
        Button(action: onCancel) {
            ctaLabel(viewModel.cancelCTA)
        }
        .buttonStyle(GiniButtonStyle(GiniBankConfiguration.shared.primaryButtonConfiguration))
        .accessibilityIdentifier(FraudWarningAccessibilityIdentifier.cancelButton.rawValue)
    }

    private var proceedButton: some View {
        Button(action: onProceed) {
            ctaLabel(viewModel.proceedCTA)
        }
        .buttonStyle(GiniButtonStyle(GiniBankConfiguration.shared.secondaryButtonConfiguration))
        .accessibilityIdentifier(FraudWarningAccessibilityIdentifier.proceedButton.rawValue)
    }

    /**
     Shared CTA label. `GiniButtonStyle` paints the background on the label's
     bounds, so the inner margin has to live here: horizontal padding keeps
     wrapped text off the button edges, vertical padding keeps ascenders
     (the "Ü" in "Überweisung") clear of the top edge once the label is taller
     than `buttonMinHeight`. `fixedSize(vertical:)` guarantees multi-line
     wrapping instead of truncation at accessibility sizes.
     */
    private func ctaLabel(_ title: String) -> some View {
        Text(title)
            .font(Font(giniFont: FraudWarningFonts.font(.bodyBold)))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Constants.buttonHorizontalPadding)
            .padding(.vertical, Constants.buttonVerticalPadding)
            .frame(maxWidth: .infinity,
                   minHeight: Constants.buttonMinHeight,
                   maxHeight: .infinity)
    }

    private enum Constants {
        static let majorSectionSpacing: CGFloat = 32
        static let topBlockSpacing: CGFloat = 24
        static let outerPadding: CGFloat = 24
        /**
         Top padding from the sheet edge to the warning icon. Matches Figma's
         outer sheet `pt-32` plus the content wrapper's internal `pt-16`, so
         the icon sits 48pt below the sheet edge.
         */
        static let topPadding: CGFloat = 48
        /** Gap between the sender card and the "The following IBANs were detected" header. Matches Figma's `space-350`. */
        static let senderToSectionHeaderSpacing: CGFloat = 20
        /** Gap between the "The following IBANs were detected" header and the IBAN rows block. Figma literal 11pt (not a named token). */
        static let sectionHeaderToRowsSpacing: CGFloat = 11
        /** First row has no top padding so the 11pt header→rows VStack gap maps straight to Figma's 11pt label-to-content distance. */
        static let firstFlushRowPadding = EdgeInsets.vertical(top: 0, bottom: 12)
        /** Last row drops its bottom padding so the row's content sits flush with the section's bottom edge (used by the country variant where there's no containing card). */
        static let lastFlushRowPadding = EdgeInsets.vertical(top: 12, bottom: 0)
        /** 12pt vertical breathing room between rows but flush to the content left/right edge, so the labels line up with the "The following IBANs were detected" header and the Sender card's outer edge. */
        static let flushRowPadding = EdgeInsets.vertical(top: 12, bottom: 12)
        /** QR variant's header→rows gap: Figma's `space-250` — the rows container supplies its own 12pt top padding via `flushRowPadding`, so the visual distance from header to the first row's content is 12pt (gap) + 12pt (row padding) = 24pt. */
        static let headerToRowsCardSpacing: CGFloat = 12
        static let titleToSubtitleSpacing: CGFloat = 12
        static let buttonSpacing: CGFloat = 12
        static let buttonMinHeight: CGFloat = 50
        /** Inner margin between the CTA text and the button's leading/trailing edge. */
        static let buttonHorizontalPadding: CGFloat = 16
        /** Inner margin above/below the CTA text; only visible once the label outgrows `buttonMinHeight`. */
        static let buttonVerticalPadding: CGFloat = 8

        static let iconBackgroundSize: CGFloat = 50

        static let expandableCornerRadius: CGFloat = 12
    }
}

private extension EdgeInsets {
    /** `EdgeInsets` shortcut for row paddings that use horizontal 0 and set only top/bottom. Reduces visual noise at the many `firstFlushRowPadding` / `flushRowPadding` / `lastFlushRowPadding` constant sites. */
    static func vertical(top: CGFloat, bottom: CGFloat) -> EdgeInsets {
        EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 0)
    }
}
