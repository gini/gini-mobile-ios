//
//  DemoHomeView.swift
//  GiniBankSDKExample
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit
import GiniCaptureSDK
import GiniBankSDK

/**
 Banking-style home screen for demos: "Powered by Gini" header with settings, balance card with
 the Photo Payment call to action, a strip of Gini feature cards and the most recent transactions
 captured through Photo Payment.

 Layout only. Every tap is forwarded to `DemoHomeViewModel`.
 */
struct DemoHomeView: View {

    @ObservedObject var viewModel: DemoHomeViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var logoHeight = Constants.logoHeight
    @ScaledMetric(relativeTo: .headline) private var avatarSize = Constants.avatarSize
    @ScaledMetric(relativeTo: .footnote) private var attachmentIconSize = Constants.attachmentIconSize
    @ScaledMetric(relativeTo: .footnote) private var attachmentMaxWidth = Constants.attachmentMaxWidth

    /** Light-appearance accent in both modes so `onAccent` text keeps a WCAG AA ratio in dark mode too. */
    private let accent = Color(uiColor: UIColor.GiniBank.accent1
        .resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
    private let onAccent = Color(uiColor: UIColor.GiniBank.light1)
    private let screenBackground = Color(uiColor: GiniColor(light: .GiniBank.light1, dark: .GiniBank.dark2).uiColor())
    private let avatarBackground = Color(uiColor: GiniColor(light: .GiniBank.light2, dark: .GiniBank.dark3).uiColor())
    private let outline = Color(uiColor: GiniColor(light: .GiniBank.light3, dark: .GiniBank.dark4).uiColor())
    private var accentTint: Color { accent.opacity(Constants.tintOpacity) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
                header
                balanceCard
                featuresSection
                transactionsSection
                metaInformation
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.bottom, Constants.sectionSpacing)
        }
        .background(screenBackground)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            HStack(spacing: Constants.logoSpacing) {
                Text(DemoScreenStrings.poweredBy.localized)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                Image(ImageAsset.giniLogo.rawValue)
                    .resizable()
                    .scaledToFit()
                    .frame(height: logoHeight)
                    .accessibilityLabel(DemoScreenStrings.giniLogoLabel.localized)
            }
            .accessibilityElement(children: .combine)
            .accessibilityRemoveTraits(.isImage)
            Spacer()
            Button(action: viewModel.settingsTapped) {
                Image(ImageAsset.settingsIcon.rawValue)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                    .foregroundStyle(accent)
                    .frame(minWidth: Constants.minimumTapTarget, minHeight: Constants.minimumTapTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(DemoScreenStrings.settingsButtonTitle.localized)
            .accessibilityIdentifier(MainScreenAccessibilityIdentifiers.settingsButton.rawValue)
        }
        .padding(.top, Constants.settingsTopPadding - Constants.hitPadding)
        .padding(.trailing, -Constants.hitPadding)
    }

    // MARK: - Balance card

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: Constants.cardInnerSpacing) {
            VStack(alignment: .leading, spacing: Constants.cardInnerSpacing) {
                Text(DemoScreenStrings.balanceTitle.localized)
                    .font(.subheadline)
                Text(viewModel.balanceLabel)
                    .font(.largeTitle.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(Constants.balanceMinimumScale)
                Text(viewModel.accountNumber)
                    .font(.caption)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(viewModel.balanceAccessibilityLabel)
            Button(action: viewModel.photoPaymentTapped) {
                Label(DemoScreenStrings.photoPaymentButtonTitle.localized, systemImage: "camera.fill")
                    .font(.headline)
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity, minHeight: Constants.buttonHeight)
                    .background(onAccent, in: Capsule())
            }
            .padding(.top, Constants.cardInnerSpacing)
            .accessibilityIdentifier(MainScreenAccessibilityIdentifiers.photoPaymentButton.rawValue)
        }
        .foregroundStyle(onAccent)
        .padding(Constants.cardPadding)
        .background(accent, in: RoundedRectangle(cornerRadius: Constants.cardCornerRadius, style: .continuous))
    }

    // MARK: - Gini features

    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: Constants.headerSpacing) {
            sectionHeader(title: DemoScreenStrings.featuresTitle.localized,
                          hint: DemoScreenStrings.featuresSeeAllHint.localized,
                          action: viewModel.seeAllFeaturesTapped,
                          identifier: MainScreenAccessibilityIdentifiers.featuresSeeAllButton.rawValue)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Constants.headerSpacing) {
                    ForEach(viewModel.features) { feature in
                        featureCard(feature)
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Constants.headerSpacing) {
                        ForEach(viewModel.features) { feature in
                            featureCard(feature)
                        }
                    }
                    .padding(.horizontal, Constants.horizontalPadding)
                }
                .padding(.horizontal, -Constants.horizontalPadding)
            }
        }
    }

    private func featureCard(_ feature: DemoHomeViewModel.Feature) -> some View {
        Button {
            viewModel.featureTapped(feature)
        } label: {
            VStack(alignment: .leading, spacing: Constants.cardInnerSpacing) {
                Image(systemName: feature.systemImage)
                    .font(.body)
                    .foregroundStyle(accent)
                    .frame(width: Constants.featureIconTile, height: Constants.featureIconTile)
                    .background(accentTint,
                                in: RoundedRectangle(cornerRadius: Constants.smallCornerRadius, style: .continuous))
                    .accessibilityHidden(true)
                Text(feature.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(feature.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : Constants.featureCardWidth, alignment: .leading)
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
            .padding(Constants.featureCardPadding)
            .background(
                RoundedRectangle(cornerRadius: Constants.featureCornerRadius, style: .continuous)
                    .strokeBorder(outline)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Recent transactions

    private var transactionsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(title: DemoScreenStrings.transactionsTitle.localized,
                          hint: DemoScreenStrings.transactionsSeeAllHint.localized,
                          action: viewModel.seeAllTransactionsTapped,
                          identifier: MainScreenAccessibilityIdentifiers.transactionListButton.rawValue)
                .padding(.bottom, Constants.cardInnerSpacing)
            if viewModel.transactions.isEmpty {
                Text(DemoScreenStrings.transactionsEmpty.localized)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Constants.rowVerticalPadding)
            } else {
                ForEach(viewModel.transactions) { row in
                    Button {
                        viewModel.transactionTapped(row)
                    } label: {
                        transactionRow(row)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(row.accessibilityLabel)
                    Divider()
                }
            }
        }
    }

    private func transactionRow(_ row: DemoHomeViewModel.TransactionRow) -> some View {
        HStack(alignment: .top, spacing: Constants.headerSpacing) {
            Text(row.initials)
                .font(.headline)
                .foregroundStyle(.primary)
                .frame(width: avatarSize, height: avatarSize)
                .background(avatarBackground, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Constants.rowTextSpacing) {
                Text(row.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                if dynamicTypeSize.isAccessibilitySize {
                    amountText(row.amountLabel)
                }
                Text(row.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ForEach(row.attachments, id: \.documentId) { attachment in
                    attachmentChip(attachment)
                        .padding(.top, Constants.cardInnerSpacing)
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: Constants.cardInnerSpacing)
                amountText(row.amountLabel)
            }
        }
        .padding(.vertical, Constants.rowVerticalPadding)
    }

    private func amountText(_ amount: String) -> some View {
        Text(amount)
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func attachmentChip(_ attachment: Attachment) -> some View {
        HStack(spacing: Constants.logoSpacing) {
            Image(uiImage: attachment.type.icon ?? UIImage())
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: attachmentIconSize, height: attachmentIconSize)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(attachment.filename)
                .font(.footnote)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, Constants.cardInnerSpacing)
        .padding(.vertical, Constants.attachmentVerticalPadding)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : attachmentMaxWidth, alignment: .leading)
        .background(
            Capsule().strokeBorder(outline)
        )
    }

    // MARK: - Shared

    private func sectionHeader(title: String,
                               hint: String,
                               action: @escaping () -> Void,
                               identifier: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: action) {
                Text(DemoScreenStrings.seeAll.localized)
                    .font(.subheadline)
                    .foregroundStyle(accent)
                    .frame(minWidth: Constants.minimumTapTarget, minHeight: Constants.minimumTapTarget)
                    .contentShape(Rectangle())
            }
            .padding(.vertical, -Constants.hitPadding)
            .accessibilityHint(hint)
            .accessibilityIdentifier(identifier)
        }
    }

    // MARK: - Meta information

    private var metaInformation: some View {
        Text(viewModel.metaInformation)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(MainScreenAccessibilityIdentifiers.metaInformationLabel.rawValue)
    }
}

private enum Constants {
    static let horizontalPadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 24
    static let headerSpacing: CGFloat = 12
    static let cardPadding: CGFloat = 20
    static let cardCornerRadius: CGFloat = 24
    static let cardInnerSpacing: CGFloat = 8
    static let buttonHeight: CGFloat = 52
    static let iconSize: CGFloat = 24
    static let hitPadding: CGFloat = 10
    static let minimumTapTarget: CGFloat = 44
    static let settingsTopPadding: CGFloat = 20
    static let balanceMinimumScale: CGFloat = 0.6
    static let featureCardWidth: CGFloat = 150
    static let featureCardPadding: CGFloat = 16
    static let featureCornerRadius: CGFloat = 16
    static let featureIconTile: CGFloat = 36
    static let smallCornerRadius: CGFloat = 8
    static let avatarSize: CGFloat = 40
    static let rowTextSpacing: CGFloat = 2
    static let rowVerticalPadding: CGFloat = 12
    static let attachmentIconSize: CGFloat = 16
    static let attachmentVerticalPadding: CGFloat = 4
    static let attachmentMaxWidth: CGFloat = 160
    static let logoHeight: CGFloat = 18
    static let logoSpacing: CGFloat = 4
    static let tintOpacity: Double = 0.12
}
