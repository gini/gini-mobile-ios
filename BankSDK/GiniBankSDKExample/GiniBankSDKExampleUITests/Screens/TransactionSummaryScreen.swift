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

    // MARK: - Value fields (identifier-based)

    /**
     Snapshot of one extraction row's editable value field.
     */
    struct ExtractionField {
        /**
         The text currently shown in the row's value text field.
         */
        let value: String
        /**
         Indicates whether the value text field accepts input (`ExtractionResultCell.isEditable`).
         */
        let isEnabled: Bool
    }

    /**
     Rows the demo app always renders in the SEPA flow — `ScreenAPICoordinator` adds the
     editable SEPA fields even when the backend did not extract them, and keeps them editable.
     */
    static let sepaEditableFieldNames = ["iban",
                                         "bic",
                                         "amountToPay",
                                         "paymentRecipient",
                                         "paymentPurpose",
                                         "paymentReference",
                                         "instantPayment"]

    /**
     Rows that belong only to the SEPA flow and must never appear in the cross-border
     Transfer Summary.
     */
    static let sepaOnlyFieldNames = ["iban",
                                     "amountToPay",
                                     "paymentRecipient",
                                     "paymentPurpose",
                                     "paymentReference",
                                     "instantPayment",
                                     "paymentDueDate",
                                     "paymentState"]

    /**
     Cross-border rows named by the CX Xray cases that a valid CX invoice must produce.
     */
    static let crossBorderRequiredFieldNames = ["creditorName",
                                                "instructedAmount",
                                                "currency",
                                                "creditorCountry"]

    /**
     Cross-border account identifiers — a valid CX invoice yields at least one of them.
     */
    static let crossBorderAccountFieldNames = ["creditorIBAN",
                                               "creditorAccountNumber"]

    /**
     Cross-border rows that must never appear in the SEPA Transfer Summary: the rows named
     by the SEPA regression Xray case plus the creditor name and IBAN, so no leaked CX row
     goes unnoticed.
     */
    static let crossBorderOnlyFieldNames = ["creditorAccountNumber",
                                            "creditorCountry",
                                            "instructedAmount",
                                            "creditorIBAN",
                                            "creditorName"]

    /**
     The value text field of an extraction row. The demo app sets the field's
     accessibility identifier to the raw extraction name (`ExtractionResultCell`), so the
     lookup never matches the row's title label. Scrolls the table until the field is
     hittable, because off-screen cells do not exist for XCUITest queries.
     - Parameters:
       - name: Raw extraction name, e.g. `iban` or `creditorName`.
     - Returns: The value text field.
     */
    func valueField(named name: String) -> XCUIElement {
        let field = app.textFields[name].firstMatch
        let table = app.tables.firstMatch
        var swipes = 0
        while !(field.exists && field.isHittable) && swipes < Constants.maxSwipesPerDirection {
            table.swipeDown()
            swipes += 1
        }
        swipes = 0
        while !(field.exists && field.isHittable) && swipes < Constants.maxSwipesPerDirection {
            table.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertTrue(field.waitForExistence(timeout: Constants.fieldTimeout),
                      "Value field for extraction '\(name)' not found in the Transfer Summary screen.")
        /// `isHittable` ignores the keyboard; scroll on until the field sits above it.
        let keyboard = app.keyboards.firstMatch
        swipes = 0
        while keyboard.exists
                && field.frame.maxY > keyboard.frame.minY
                && swipes < Constants.maxSwipesPerDirection {
            table.swipeUp(velocity: .slow)
            swipes += 1
        }
        return field
    }

    /**
     Scrolls through the whole Transfer Summary table and records every extraction row's
     value field, keyed by its raw extraction name. Stops when a swipe reveals no new row.
     - Returns: The rows found, keyed by extraction name.
     */
    func collectExtractionFields() -> [String: ExtractionField] {
        XCTAssertTrue(doneButton.waitForExistence(timeout: Constants.screenTimeout),
                      "Transfer Summary screen did not appear.")
        let table = app.tables.firstMatch
        XCTAssertTrue(table.textFields.firstMatch.waitForExistence(timeout: Constants.fieldTimeout),
                      "Transfer Summary rows did not render.")
        var fields: [String: ExtractionField] = [:]
        var swipes = 0
        while true {
            let countBefore = fields.count
            for field in table.textFields.allElementsBoundByIndex {
                let name = field.identifier
                guard !name.isEmpty, fields[name] == nil else { continue }
                fields[name] = ExtractionField(value: (field.value as? String) ?? "",
                                               isEnabled: field.isEnabled)
            }
            let foundNothingNew = swipes > 0 && fields.count == countBefore
            if foundNothingNew || swipes >= Constants.maxCollectSwipes {
                break
            }
            /// A slow swipe moves less than one screen, so no row is skipped between snapshots.
            table.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertFalse(fields.isEmpty, "No extraction value fields found in the Transfer Summary screen.")
        return fields
    }

    /**
     Asserts that every named row is present and its value field is editable.
     - Parameters:
       - names: Raw extraction names.
       - fields: Rows collected with `collectExtractionFields()`.
     */
    func assertRowsArePresentAndEditable(_ names: [String],
                                         in fields: [String: ExtractionField],
                                         file: StaticString = #filePath,
                                         line: UInt = #line) {
        for name in names {
            guard let field = fields[name] else {
                XCTFail("Expected row '\(name)' in the Transfer Summary screen.", file: file, line: line)
                continue
            }
            XCTAssertTrue(field.isEnabled, "Row '\(name)' should be editable.", file: file, line: line)
        }
    }

    /**
     Asserts that every named row is present and shows a non-empty extracted value.
     - Parameters:
       - names: Raw extraction names.
       - fields: Rows collected with `collectExtractionFields()`.
     */
    func assertRowsHaveValues(_ names: [String],
                              in fields: [String: ExtractionField],
                              file: StaticString = #filePath,
                              line: UInt = #line) {
        for name in names {
            let value = fields[name]?.value ?? ""
            XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty,
                           "Row '\(name)' should show an extracted value.",
                           file: file,
                           line: line)
        }
    }

    /**
     Asserts that none of the named rows is present.
     - Parameters:
       - names: Raw extraction names.
       - fields: Rows collected with `collectExtractionFields()`.
     */
    func assertRowsAreAbsent(_ names: [String],
                             in fields: [String: ExtractionField],
                             file: StaticString = #filePath,
                             line: UInt = #line) {
        for name in names {
            XCTAssertNil(fields[name], "Row '\(name)' must not appear in this flow.", file: file, line: line)
        }
    }

    /**
     Asserts that the Transfer Summary shows a cross-border extraction result: the CX rows
     named by the Xray cases carry values, at least one account identifier is filled, every
     row is editable, and no SEPA-only row is rendered.
     - Parameters:
       - fields: Rows collected with `collectExtractionFields()`.
     */
    func assertCrossBorderExtractions(in fields: [String: ExtractionField],
                                      file: StaticString = #filePath,
                                      line: UInt = #line) {
        assertRowsHaveValues(Self.crossBorderRequiredFieldNames, in: fields, file: file, line: line)
        let filledAccountFields = Self.crossBorderAccountFieldNames.filter {
            !(fields[$0]?.value ?? "").isEmpty
        }
        XCTAssertFalse(filledAccountFields.isEmpty,
                       "Expected a value in one of \(Self.crossBorderAccountFieldNames).",
                       file: file,
                       line: line)
        let readOnlyRows = fields.filter { !$0.value.isEnabled }.keys.sorted()
        XCTAssertTrue(readOnlyRows.isEmpty,
                      "All cross-border rows should be editable; read-only: \(readOnlyRows).",
                      file: file,
                      line: line)
        assertRowsAreAbsent(Self.sepaOnlyFieldNames, in: fields, file: file, line: line)
    }

    /**
     Asserts that the Transfer Summary shows a SEPA extraction result: the SEPA rows are
     present and editable, the key SEPA values are filled, and no cross-border row is rendered.
     - Parameters:
       - fields: Rows collected with `collectExtractionFields()`.
     */
    func assertSEPAExtractions(in fields: [String: ExtractionField],
                               file: StaticString = #filePath,
                               line: UInt = #line) {
        assertRowsArePresentAndEditable(Self.sepaEditableFieldNames, in: fields, file: file, line: line)
        assertRowsHaveValues(["iban", "amountToPay"], in: fields, file: file, line: line)
        assertRowsAreAbsent(Self.crossBorderOnlyFieldNames, in: fields, file: file, line: line)
    }

    /**
     Replaces the value of an editable extraction row by typing into its text field.
     - Parameters:
       - name: Raw extraction name.
       - newValue: The text to enter.
     */
    func replaceValue(named name: String,
                      with newValue: String) {
        let field = valueField(named: name)
        /// Tapping the trailing edge places the cursor after the existing text,
        /// so the deletes below remove all of it.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let currentValue = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count))
        field.typeText(newValue)
    }
}

// MARK: - Constants

private extension TransactionSummaryScreen {
    enum Constants {
        static let maxSwipesPerDirection = 6
        static let maxCollectSwipes = 20
        static let fieldTimeout: TimeInterval = 5
        static let screenTimeout: TimeInterval = 30
    }
}
