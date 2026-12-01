//
//  FraudWarningFonts.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit
import GiniUtilites

enum FraudWarningFonts {

    static func font(_ style: UIFont.TextStyle) -> UIFont {
        GiniBankConfiguration.shared.textStyleFonts[style] ?? UIFont.preferredFont(forTextStyle: style)
    }

    static var rowConfiguration: GiniOptionRow.FontConfiguration {
        GiniOptionRow.FontConfiguration(title: font(.caption1),
                                        content: font(.body),
                                        footer: font(.caption2))
    }

    static var sheetConfiguration: IBANSelectionSheetViewModel.FontConfig {
        IBANSelectionSheetViewModel.FontConfig(title: font(.title3),
                                               validationError: font(.footnote),
                                               footerHint: font(.footnote),
                                               continueCTA: font(.body))
    }
}
