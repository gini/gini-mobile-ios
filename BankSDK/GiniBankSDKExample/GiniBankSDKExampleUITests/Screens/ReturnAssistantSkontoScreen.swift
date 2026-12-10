//
//  ReturnAssistantSkontoScreen.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Page object for the Skonto parts of the Return Assistant flow: the Skonto row and the
 footer of the "Digital invoice" screen, and the Skonto screen opened from that row's Edit
 button (`DigitalInvoiceSkontoViewController`).

 The SDK sets no accessibility identifiers on these views, so elements are matched by the
 SDK's English / German strings. Amounts follow the device region (`3,16` or `3.16`), so
 texts that carry an amount are matched with regular expressions — see `amountPattern(_:)`.
 */
class ReturnAssistantSkontoScreen {

    let app: XCUIApplication

    /**
     Row title, also the Skonto screen's navigation title (`ginibank.skonto.screen.title`).
     */
    let skontoTitle: String

    /**
     Title of the Edit button in the Skonto row (`ginibank.digitalinvoice.lineitem.editbutton`).
     */
    let editTitle: String

    /**
     Back button on the Skonto screen — the RA screen title plus "Back".
     */
    let backButton: XCUIElement

    /**
     Help button in the navigation bar.
     */
    let helpButton: XCUIElement

    /**
     Invoice preview row on the Skonto screen (`ginibank.skonto.invoice.title` / `.subtitle`).
     */
    let invoicePreviewTitle: XCUIElement
    let invoicePreviewSubtitle: XCUIElement

    /**
     "With Skonto discount" section title and its "• Active" status on the Skonto screen.
     */
    let withDiscountTitle: XCUIElement
    let activeStatus: XCUIElement

    /**
     Regex templates of the info texts (`ginibank.skonto.infobanner.*`). `%PERCENT%` is
     replaced by the percentage pattern; `%DAYS%` by a day-count pattern.
     */
    private let normalMessageTemplate: String
    private let todayMessageTemplate: String
    private let cashMessageTemplate: String
    private let cashTodayMessageTemplate: String
    private let expiredMessageTemplate: String
    private let savingsPrefix: String
    private let percentageBadgeTemplate: String
    private let finalAmountPrefix: String

    init(app: XCUIApplication, locale: String) {
        self.app = app
        switch locale {
        case "en":
            skontoTitle = "Skonto discount"
            editTitle = "Edit"
            backButton = app.buttons["Digital invoice Back"]
            helpButton = app.navigationBars.buttons["Help"]
            invoicePreviewTitle = app.staticTexts["Invoice"]
            invoicePreviewSubtitle = app.staticTexts["Tap to view"]
            withDiscountTitle = app.staticTexts["With Skonto discount"]
            activeStatus = app.staticTexts["• Active"]
            normalMessageTemplate = "Pay in %DAYS%: receive %PERCENT% Skonto discount"
            todayMessageTemplate = "Pay today: receive %PERCENT% Skonto discount"
            cashMessageTemplate = "Pay in cash within the next %DAYS% and receive a %PERCENT% Skonto discount"
            cashTodayMessageTemplate = "Pay in cash today and receive a %PERCENT% Skonto discount"
            expiredMessageTemplate = "The %PERCENT% Skonto discount has expired"
            savingsPrefix = "Save "
            percentageBadgeTemplate = "%PERCENT% Skonto"
            finalAmountPrefix = "Final amount"
        case "de":
            skontoTitle = "Skonto"
            editTitle = "Bearbeiten"
            backButton = app.buttons["Digitale Rechnung Zurück"]
            helpButton = app.navigationBars.buttons["Hilfe"]
            invoicePreviewTitle = app.staticTexts["Rechnung"]
            invoicePreviewSubtitle = app.staticTexts["Zur Ansicht hier tippen"]
            withDiscountTitle = app.staticTexts["Mit Skonto"]
            activeStatus = app.staticTexts["• Aktiviert"]
            normalMessageTemplate = "Zahlung in %DAYS%: %PERCENT% Skonto"
            todayMessageTemplate = "Zahlung heute: %PERCENT% Skonto"
            cashMessageTemplate = "Zahlen Sie diese Rechnung innerhalb von %DAYS% in bar und Sie erhalten %PERCENT% Skonto"
            cashTodayMessageTemplate = "Zahlen Sie heute bar und erhalten Sie %PERCENT% Skonto"
            expiredMessageTemplate = "Die %PERCENT% Skonto sind abgelaufen"
            savingsPrefix = ""
            percentageBadgeTemplate = "%PERCENT% Skonto"
            finalAmountPrefix = "Betrag nach Abzug"
        default:
            fatalError("Locale \(locale) is not supported")
        }
    }

    // MARK: - Patterns

    /**
     Regex matching an amount in either decimal format, e.g. `"3.16"` → `3[.,]16`.
     */
    static func amountPattern(_ amount: String) -> String {
        amount.replacingOccurrences(of: ".", with: "[.,]")
    }

    /**
     Regex matching a percentage as the SDK formats it (`3%` or `3 %`).
     */
    static func percentPattern(_ percent: Int) -> String {
        "\(percent)\\s?%"
    }

    /**
     Regex matching a day count ("14 days", "1 day", "14 Tagen").
     - Parameters:
       - days: The exact count, or `nil` for any count (real-backend fixtures).
     */
    static func daysPattern(_ days: Int?) -> String {
        let count = days.map(String.init) ?? "\\d+"
        return "\(count) \\S+"
    }

    private func fill(_ template: String, percent: Int, days: Int? = nil) -> String {
        NSRegularExpression.escapedPattern(for: template)
            .replacingOccurrences(of: "%PERCENT%", with: Self.percentPattern(percent))
            .replacingOccurrences(of: "%DAYS%", with: Self.daysPattern(days))
    }

    func normalMessagePattern(percent: Int, days: Int?) -> String {
        fill(normalMessageTemplate, percent: percent, days: days)
    }

    func todayMessagePattern(percent: Int) -> String {
        fill(todayMessageTemplate, percent: percent)
    }

    func cashMessagePattern(percent: Int, days: Int) -> String {
        fill(cashMessageTemplate, percent: percent, days: days)
    }

    func cashTodayMessagePattern(percent: Int) -> String {
        fill(cashTodayMessageTemplate, percent: percent)
    }

    func expiredMessagePattern(percent: Int) -> String {
        fill(expiredMessageTemplate, percent: percent)
    }

    // MARK: - Digital invoice (RA) screen

    /**
     The Skonto cell of the RA table — the cell holding the "Skonto discount" title.
     */
    var skontoRow: XCUIElement {
        app.cells.containing(NSPredicate(format: "label == %@", skontoTitle)).firstMatch
    }

    /**
     The Skonto switch inside the row. Its label changes with the state, so it is found
     through the row, not by label.
     */
    var skontoSwitch: XCUIElement {
        skontoRow.switches.firstMatch
    }

    /**
     The Edit button of the Skonto row.
     */
    var skontoEditButton: XCUIElement {
        skontoRow.buttons[editTitle]
    }

    /**
     `true` when the Skonto switch is on (`UISwitch` reports `"1"`).
     */
    var isSkontoSwitchOn: Bool {
        skontoSwitch.value as? String == "1"
    }

    /**
     An element of the Skonto row that shows text matching the regex.

     The row's info text is usually its own static text. After the switch is toggled on
     screen, iOS exposes it only inside the switch's combined accessibility label
     ("Pay in 638 days: …, Skonto discount") although it is visible — so the lookup also
     accepts a row element whose comma-separated label contains the text.
     */
    func rowText(matching pattern: String) -> XCUIElement {
        let anyPart = "(.*, )?\(pattern)(, .*)?"
        return skontoRow.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES %@", anyPart)).firstMatch
    }

    /**
     The row's saved-amount label, e.g. `-3,16 EUR` — static texts only, because the switch
     label also carries the amount while it is on.
     */
    private func rowStaticText(matching pattern: String) -> XCUIElement {
        skontoRow.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }

    /**
     The row's saved-amount label, e.g. `-3,16 EUR`.
     */
    func rowSavedAmount(_ amount: String) -> XCUIElement {
        rowStaticText(matching:"-\\s?\(Self.amountPattern(amount))\\s?(EUR|€)")
    }

    /**
     `true` when the element is on screen with a visible size. The SDK hides the saved
     amount through a stack view, which keeps the label in the tree with height 0.
     */
    static func isVisible(_ element: XCUIElement) -> Bool {
        element.exists && element.frame.height > 0 && element.frame.width > 0
    }

    /**
     Footer badge with the Skonto percentage, e.g. "3% Skonto".
     */
    func footerPercentageBadge(percent: Int) -> XCUIElement {
        let pattern = fill(percentageBadgeTemplate, percent: percent)
        return app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }

    /**
     Footer "Save 3,16 EUR" text (German: "3,16 EUR sparen").
     */
    func footerSavings(amount: String) -> XCUIElement {
        let amountPart = "\(Self.amountPattern(amount))\\s?(EUR|€)"
        let pattern = savingsPrefix.isEmpty
            ? "\(amountPart) sparen"
            : "\(NSRegularExpression.escapedPattern(for: savingsPrefix))\(amountPart)"
        return app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }

    /**
     Any footer savings text, whatever the amount.
     */
    var anyFooterSavings: XCUIElement {
        let pattern = savingsPrefix.isEmpty
            ? ".* sparen"
            : "\(NSRegularExpression.escapedPattern(for: savingsPrefix)).*"
        return app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }

    /**
     Any footer percentage badge ("… Skonto").
     */
    var anyFooterPercentageBadge: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", ".*%\\s?Skonto")).firstMatch
    }

    /**
     Footer total, e.g. "102,04 EUR".
     */
    func footerTotal(amount: String) -> XCUIElement {
        let pattern = "\(Self.amountPattern(amount))\\s?(EUR|€)"
        return app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", pattern)).firstMatch
    }

    // MARK: - Skonto screen (opened from RA)

    /**
     Navigation bar of the Skonto screen.
     */
    var navigationBar: XCUIElement {
        app.navigationBars[skontoTitle]
    }

    /**
     The info banner of the Skonto screen. It is an accessibility container whose value
     is the banner text.
     */
    func infoBanner(matching pattern: String) -> XCUIElement {
        app.otherElements.matching(NSPredicate(format: "value MATCHES %@", pattern)).firstMatch
    }

    /**
     The "Final amount" field; its accessibility value is "Final amount: <amount>".
     */
    func finalAmountField(amount: String) -> XCUIElement {
        let pattern = "\(NSRegularExpression.escapedPattern(for: finalAmountPrefix)).*\(Self.amountPattern(amount)).*"
        return app.otherElements.matching(NSPredicate(format: "value MATCHES %@", pattern)).firstMatch
    }

    /**
     Labels of every visible static text — attached to failure messages so a BrowserStack
     failure shows what was on screen.
     */
    func visibleTexts() -> String {
        app.staticTexts.allElementsBoundByIndex
            .map(\.label)
            .filter { !$0.isEmpty }
            .joined(separator: " | ")
    }
}
