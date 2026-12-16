//
//  ReturnAssistantScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest

class ReturnAssistantScreen {
    
    let app: XCUIApplication
    let getStartedButton: XCUIElement
    let digitalInvoiceTitleText: XCUIElement
    let cancelButtonNavigation: XCUIElement
    let helpButton: XCUIElement
    let editButton: XCUIElement
    let nameTextField: XCUIElement
    let priceTextField: XCUIElement
    let quantityTextField: XCUIElement
    let plusButton: XCUIElement
    let minusButton: XCUIElement
    let proceedButton: XCUIElement
    let saveButton: XCUIElement
    var doneKeyboard: XCUIElement

    /**
     Title of the Skonto row (`ginibank.skonto.screen.title`) — the SDK sets no
     accessibility identifiers on the row, so it is found by this text.
     */
    private let skontoRowTitle: String

    /**
     Title of the Edit buttons (`ginibank.digitalinvoice.lineitem.editbutton`).
     */
    private let editButtonTitle: String

    /**
     Prefix of the footer savings text: "Save 3,16 EUR" in English, "3,16 EUR sparen" in German.
     */
    private let footerSavingsPattern: String


    init(app: XCUIApplication, locale: String) {
        self.app = app
        switch locale {
        case "en":
            helpButton = app.buttons["Help"]
            getStartedButton = app.staticTexts["Get started"]
            digitalInvoiceTitleText = app.staticTexts["Digital invoice"]
            cancelButtonNavigation = app.navigationBars.buttons["Cancel"]
            editButtonTitle = "Edit"
            editButton = app.buttons[editButtonTitle]
            proceedButton = app.buttons["Confirm and proceed"]
            saveButton = app.buttons["Save"]
            minusButton = app.buttons["Decrease quantity"]
            plusButton = app.buttons["Increase quantity"]
            doneKeyboard = app.buttons["Done"]
            skontoRowTitle = "Skonto discount"
            footerSavingsPattern = "Save %AMOUNT%"

        case "de":
            helpButton = app.buttons["Hilfe"]
            getStartedButton = app.buttons["Los geht’s"]
            digitalInvoiceTitleText = app.staticTexts["Digitale Rechnung"]
            cancelButtonNavigation = app.navigationBars.buttons["Abbrechen"]
            editButtonTitle = "Bearbeiten"
            editButton = app.buttons[editButtonTitle]
            proceedButton = app.buttons["Bestätigen und weiter"]
            saveButton = app.buttons["Speichern"]
            minusButton = app.buttons["Anzahl verringern"]
            plusButton = app.buttons["Anzahl erhöhen"]
            doneKeyboard = app.buttons["Fertig"]
            skontoRowTitle = "Skonto"
            footerSavingsPattern = "%AMOUNT% sparen"
        default:
            fatalError("Locale \(locale) is not supported")
        }
        /// Identifier-driven (set in the SDK's EditLineItemView components) — positional
        /// indices broke whenever a hierarchy change shifted the text field order.
        nameTextField = app.textFields[EditLineItemAccessibilityIdentifiers.nameTextField]
        priceTextField = app.textFields[EditLineItemAccessibilityIdentifiers.priceTextField]
        quantityTextField = app.textFields[EditLineItemAccessibilityIdentifiers.quantityTextField]
    }

    // MARK: - Skonto row and footer

    /**
     The Skonto cell of the Digital invoice table.
     */
    var skontoRow: XCUIElement {
        app.cells.containing(NSPredicate(format: "label == %@", skontoRowTitle)).firstMatch
    }

    /**
     The switch of the Skonto row. Its label changes with the state, so it is found
     through the row, not by label.
     */
    var skontoRowSwitch: XCUIElement {
        skontoRow.switches.firstMatch
    }

    /**
     The Edit button of the Skonto row.
     */
    var skontoRowEditButton: XCUIElement {
        skontoRow.buttons[editButtonTitle]
    }

    /**
     `true` when the Skonto row's switch is on (`UISwitch` reports `"1"`).
     */
    var isSkontoRowSwitchOn: Bool {
        skontoRowSwitch.value as? String == "1"
    }

    /**
     An element of the Skonto row whose text matches the regex.

     After the switch is toggled, iOS exposes the row's info text only inside the switch's
     combined accessibility label ("Pay in 638 days: …, Skonto discount"), so the lookup also
     accepts an element whose comma-separated label contains the text.
     */
    func skontoRowText(matching pattern: String) -> XCUIElement {
        let anyPart = "(.*, )?\(pattern)(, .*)?"
        return skontoRow.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES %@", anyPart)).firstMatch
    }

    /**
     `true` when the row shows the saved amount, e.g. `-3,16 EUR`. The SDK hides it through
     a stack view, which keeps the label in the tree with height 0, so the size is checked too.
     */
    func isSkontoSavedAmountVisible(_ amount: String) -> Bool {
        let pattern = "-\\s?\(eurAmountPattern(amount))"
        let label = skontoRow.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
        return label.exists && label.frame.height > 0 && label.frame.width > 0
    }

    /**
     The footer's Skonto badge, e.g. "3% Skonto". The whole label must be the badge: the
     German row info text also ends in "% Skonto" ("Zahlung in 14 Tagen: 3 % Skonto").
     - Parameter percent: The expected percentage, or `nil` for any badge.
     */
    func footerSkontoBadge(percent: Int? = nil) -> XCUIElement {
        let percentPart = percent.map { "\($0)" } ?? "\\d+([.,]\\d+)?"
        return staticText(matching: "\(percentPart)\\s?%\\s?Skonto")
    }

    /**
     The footer's savings text.
     - Parameter amount: The expected saved amount, or `nil` for any amount.
     */
    func footerSavings(amount: String? = nil) -> XCUIElement {
        let amountPart = amount.map(eurAmountPattern) ?? ".*"
        let pattern = NSRegularExpression.escapedPattern(for: footerSavingsPattern)
            .replacingOccurrences(of: "%AMOUNT%", with: amountPart)
        return staticText(matching: pattern)
    }

    /**
     The footer total, e.g. "102,04 EUR".
     */
    func footerTotal(amount: String) -> XCUIElement {
        staticText(matching: eurAmountPattern(amount))
    }

    /**
     Regex of an amount in EUR in either decimal format, e.g. `"3.16"` → `3[.,]16 EUR`;
     amounts follow the device region.
     */
    private func eurAmountPattern(_ amount: String) -> String {
        "\(amount.replacingOccurrences(of: ".", with: "[.,]"))\\s?(EUR|€)"
    }

    private func staticText(matching pattern: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }
}
