//
//  SkontoScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest

class SkontoScreen {
    
    let app: XCUIApplication
    let skontoTitleText: XCUIElement
    let backButtonNavigation: XCUIElement
    let backButtonSkontoHelp: XCUIElement
    let helpButton: XCUIElement
    let proceedButton: XCUIElement
    let skontoSwitch: XCUIElement
    let finalAmountField: XCUIElement
    let fullAmountField: XCUIElement
    let expiryDateField: XCUIElement
    let eurStaticText: XCUIElement
    let gotItButton: XCUIElement
    let iconImage: XCUIElement

    /**
     Skonto screen opened from the Return Assistant (`DigitalInvoiceSkontoViewController`):
     its navigation bar, the back button to the Digital invoice screen, the invoice preview
     row, and the "With Skonto discount" section with its "• Active" status.
     */
    let navigationBar: XCUIElement
    let backToDigitalInvoiceButton: XCUIElement
    let invoicePreviewTitle: XCUIElement
    let invoicePreviewSubtitle: XCUIElement
    let withDiscountTitle: XCUIElement
    let activeStatus: XCUIElement

    /**
     The info texts (`ginibank.skonto.infobanner.*`), shown on this screen and in the Return
     Assistant's Skonto row. `%PERCENT%` and `%DAYS%` are filled in by `infoMessagePattern`.
     */
    private let infoMessages: [InfoMessage: String]

    /**
     Title of the final amount field. The field has no text label of its own: the title and
     the amount are only in its accessibility value, "Final amount: 40,74 EUR".
     */
    private let finalAmountTitle: String

    /**
     The kinds of Skonto info text.
     */
    enum InfoMessage {
        /** "Pay in 14 days: receive 3% Skonto discount" */
        case normal
        /** "Pay today: receive 3% Skonto discount" */
        case today
        /** "Pay in cash within the next 14 days and receive a 3% Skonto discount" */
        case cash
        /** "Pay in cash today and receive a 3% Skonto discount" */
        case cashToday
        /** "The 3% Skonto discount has expired" */
        case expired
    }

    init(app: XCUIApplication, locale: String) {
        self.app = app
        
        switch locale {
        case "en":
            helpButton = app.buttons["Help"]
            proceedButton = app.buttons["Confirm and proceed"]
            skontoTitleText = app.buttons["Discount"]
            backButtonNavigation = app.buttons["Camera Back"]
            backButtonSkontoHelp = app.buttons["Skonto discount Back"]
            gotItButton = app.buttons["Understood"]
            navigationBar = app.navigationBars["Skonto discount"]
            backToDigitalInvoiceButton = app.buttons["Digital invoice Back"]
            invoicePreviewTitle = app.staticTexts["Invoice"]
            invoicePreviewSubtitle = app.staticTexts["Tap to view"]
            withDiscountTitle = app.staticTexts["With Skonto discount"]
            activeStatus = app.staticTexts["• Active"]
            infoMessages = [
                .normal: "Pay in %DAYS%: receive %PERCENT% Skonto discount",
                .today: "Pay today: receive %PERCENT% Skonto discount",
                .cash: "Pay in cash within the next %DAYS% and receive a %PERCENT% Skonto discount",
                .cashToday: "Pay in cash today and receive a %PERCENT% Skonto discount",
                .expired: "The %PERCENT% Skonto discount has expired"
            ]
            finalAmountTitle = "Final amount"
            
        case "de":
            helpButton = app.buttons["Hilfe"]
            proceedButton = app.buttons["Bestätigen und weiter"]
            skontoTitleText = app.buttons["Skonto"]
            backButtonNavigation = app.buttons["Kamera Zurück"]
            backButtonSkontoHelp = app.buttons["Skonto Zurück"]
            gotItButton = app.buttons["Verstanden"]
            navigationBar = app.navigationBars["Skonto"]
            backToDigitalInvoiceButton = app.buttons["Digitale Rechnung Zurück"]
            invoicePreviewTitle = app.staticTexts["Rechnung"]
            invoicePreviewSubtitle = app.staticTexts["Zur Ansicht hier tippen"]
            withDiscountTitle = app.staticTexts["Mit Skonto"]
            activeStatus = app.staticTexts["• Aktiviert"]
            infoMessages = [
                .normal: "Zahlung in %DAYS%: %PERCENT% Skonto",
                .today: "Zahlung heute: %PERCENT% Skonto",
                .cash: "Zahlen Sie diese Rechnung innerhalb von %DAYS% in bar und Sie erhalten %PERCENT% Skonto",
                .cashToday: "Zahlen Sie heute bar und erhalten Sie %PERCENT% Skonto",
                .expired: "Die %PERCENT% Skonto sind abgelaufen"
            ]
            finalAmountTitle = "Betrag nach Abzug"

        default:
            fatalError("Locale \(locale) is not supported")
        }
        skontoSwitch = app.switches.firstMatch
        finalAmountField = app.textFields.element(boundBy: 2)
        fullAmountField = app.textFields.element(boundBy: 3)
        expiryDateField = app.textFields.element(boundBy: 4)
        eurStaticText = app.staticTexts["EUR"]
        iconImage = app.images["info_message_icon"]

    }

    /**
     Regex of a Skonto info text. The percentage matches `3%` and `3 %`.
     - Parameters:
       - message: The kind of text.
       - percent: The Skonto percentage.
       - days: The remaining days, or `nil` for any count (real-backend documents, where the
         count depends on today's date).
     */
    func infoMessagePattern(_ message: InfoMessage, percent: Int, days: Int? = nil) -> String {
        NSRegularExpression.escapedPattern(for: infoMessages[message] ?? "")
            .replacingOccurrences(of: "%PERCENT%", with: "\(percent)\\s?%")
            .replacingOccurrences(of: "%DAYS%", with: "\(days.map(String.init) ?? "\\d+") \\S+")
    }

    /**
     The info banner; an accessibility container whose value is the banner text.
     */
    func infoBanner(matching pattern: String) -> XCUIElement {
        app.otherElements.matching(NSPredicate(format: "value MATCHES %@", pattern)).firstMatch
    }

    /**
     The final amount field, found by its exact accessibility value, e.g.
     "Final amount: 40,74 EUR" (`SkontoWithDiscountPriceView`).
     */
    func finalAmountSummary(amount: String) -> XCUIElement {
        let value = "\(finalAmountTitle): \(UITestSkontoReturnAssistantFixture.displayedEUR(amount))"
        return app.otherElements.matching(NSPredicate(format: "value == %@", value)).firstMatch
    }
}
