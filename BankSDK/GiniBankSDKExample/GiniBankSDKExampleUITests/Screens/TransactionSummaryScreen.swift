//
//  TransactionSummaryScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Page object for the Transfer Summary / Transaction Summary screen shown by the demo app
 after document analysis completes.
 */
class TransactionSummaryScreen {

    let app: XCUIApplication
    /// Bottom "Transfer now" button that submits the transfer and closes the SDK.
    let doneButton: XCUIElement
    /// Navigation bar "Cancel" button that discards the result and scans another document.
    let testNewDocumentButton: XCUIElement
    /// The first extraction cell in the table view.
    let firstExtractionCell: XCUIElement

    init(app: XCUIApplication, locale: String) {
        self.app = app

        doneButton = app.buttons[TransactionSummaryAccessibilityIdentifiers.transferNowButton.rawValue]
        switch locale {
        case "en":
            testNewDocumentButton = app.navigationBars.buttons["Cancel"]

        case "de":
            testNewDocumentButton = app.navigationBars.buttons["Abbrechen"]

        default:
            fatalError("Locale \(locale) is not supported")
        }

        firstExtractionCell = app.cells.firstMatch
    }

    /**
     Asserts that at least one extraction row is visible in the table.
     */
    func assertExtractionsAreDisplayed() {
        XCTAssertTrue(firstExtractionCell.waitForExistence(timeout: 15),
                      "Expected at least one extraction row in the Transfer Summary screen.")
    }

    /**
     Taps the "Transfer now" button to submit the transfer and close the SDK.
     */
    func tapDoneButton() {
        XCTAssertTrue(doneButton.waitForExistence(timeout: 10))
        doneButton.tap()
    }

    /**
     Returns the extraction row cell whose text field carries the raw extraction name as its
     accessibility identifier (e.g. `iban`, `paymentRecipient`); the visible caption is the
     localized label. The amount lives in the table header, not in a cell. Scrolls the table until the row is on screen,
     because off-screen table view cells do not exist for XCUITest queries.
     - Parameters:
       - name: Raw extraction name used as the row title.
     - Returns: The matching cell.
     */
    func extractionRow(named name: String) -> XCUIElement {
        let cell = app.cells.containing(.textField, identifier: name).firstMatch
        var swipeCount = 0
        while !cell.exists && swipeCount < 5 {
            app.swipeUp()
            swipeCount += 1
        }
        XCTAssertTrue(cell.waitForExistence(timeout: 5),
                      "Extraction row '\(name)' not found in the Transfer Summary screen.")
        return cell
    }

    /**
     Reads the editable value of an extraction row.
     - Parameters:
       - name: Raw extraction name used as the row title.
     - Returns: The text field content, or an empty string when the field is empty.
     */
    func extractionValue(named name: String) -> String {
        let field = extractionRow(named: name).textFields[name]
        XCTAssertTrue(field.waitForExistence(timeout: 5),
                      "Value text field for extraction '\(name)' not found.")
        return (field.value as? String) ?? ""
    }
}
