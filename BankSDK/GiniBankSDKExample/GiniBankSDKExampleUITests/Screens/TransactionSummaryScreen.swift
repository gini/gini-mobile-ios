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
    /// Navigation bar "Done" button that submits the transfer and closes the SDK.
    let doneButton: XCUIElement
    /// Footer button that triggers scanning another document.
    let testNewDocumentButton: XCUIElement
    /// The first extraction cell in the table view.
    let firstExtractionCell: XCUIElement

    init(app: XCUIApplication, locale: String) {
        self.app = app

        /// Done button is addressed by a stable identifier the host app sets on the
        /// `UIBarButtonItem` (`TransactionSummaryTableViewController.setupNavigationButtons`),
        /// so the lookup works in any locale — the host hardcodes the English title.
        doneButton = app.navigationBars.buttons[TransactionSummaryAccessibilityIdentifiers.doneButton.rawValue]

        switch locale {
        case "en":
            testNewDocumentButton = app.buttons["Test a new document"]
        case "de":
            testNewDocumentButton = app.buttons["Anderes Dokument testen"]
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
     Taps the "Done" navigation button to submit the transfer and close the SDK.
     */
    func tapDoneButton() {
        XCTAssertTrue(doneButton.waitForExistence(timeout: 10))
        doneButton.tap()
    }

    /**
     Returns the extraction row cell whose title label matches the raw extraction name
     (the demo app renders `extraction.name` verbatim as the row title, e.g. `iban`,
     `amountToPay`, `paymentRecipient`). Scrolls the table until the row is on screen,
     because off-screen table view cells do not exist for XCUITest queries.
     - Parameters:
       - name: Raw extraction name used as the row title.
     - Returns: The matching cell.
     */
    func extractionRow(named name: String) -> XCUIElement {
        let cell = app.cells.containing(.staticText, identifier: name).firstMatch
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
        let field = extractionRow(named: name).textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5),
                      "Value text field for extraction '\(name)' not found.")
        return (field.value as? String) ?? ""
    }

    /**
     Reads the value of an extraction row without failing when the row is missing.
     Unlike `extractionValue(named:)`, it scrolls the table in both directions,
     so several rows can be read in any order regardless of the backend's row order.
     - Parameters:
       - name: Raw extraction name used as the row title.
     - Returns: The text field content, or `nil` when no row with that title exists.
     */
    func extractionValueIfPresent(named name: String) -> String? {
        let cell = app.cells.containing(.staticText, identifier: name).firstMatch
        if !cell.waitForExistence(timeout: Constants.rowLookupTimeout) {
            var swipes = 0
            while !cell.exists && swipes < Constants.maxScrollSwipes {
                app.swipeUp()
                swipes += 1
            }
            /// Not below the visible rows — scroll back up past the starting point.
            swipes = 0
            while !cell.exists && swipes < Constants.maxScrollSwipes * 2 {
                app.swipeDown()
                swipes += 1
            }
        }
        guard cell.exists else { return nil }
        let field = cell.textFields.firstMatch
        guard field.waitForExistence(timeout: Constants.rowLookupTimeout) else { return nil }
        return (field.value as? String) ?? ""
    }

    /**
     Row lookup limits of `extractionValueIfPresent(named:)`.
     */
    private enum Constants {
        /** Wait for a row or its text field before scrolling or giving up. */
        static let rowLookupTimeout: TimeInterval = 2
        /** Swipes per direction while searching for an off-screen row. */
        static let maxScrollSwipes = 5
    }
}
