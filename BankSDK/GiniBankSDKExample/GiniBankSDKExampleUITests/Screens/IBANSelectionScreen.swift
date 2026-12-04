//
//  IBANSelectionScreen.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Page object for the fraud prevention IBAN selection bottom sheet
 (SwiftUI `IBANSelectionSheet`), presented on top of the fraud warning when
 the user taps "Proceed anyway" on the QR-vs-printed or combined variants.

 Elements are matched by accessibility identifier (see
 `FraudWarningAccessibilityIdentifiers`) so the page object is locale-free.
 Row taps hit the `GiniOptionRow` container via the identifier; the sheet
 updates its own radio state on tap.
 */
class IBANSelectionScreen {

    let app: XCUIApplication
    let title: XCUIElement
    let qrRow: XCUIElement
    let printedRow: XCUIElement
    let continueButton: XCUIElement
    let validationError: XCUIElement

    init(app: XCUIApplication) {
        self.app = app
        title = app.staticTexts[FraudWarningAccessibilityIdentifiers.ibanSelectionTitle.rawValue]
        /**
         `GiniOptionRow` is a composite SwiftUI view with an `onTap:` closure. XCUITest
         surfaces such rows as a tappable element whose exact query type
         (`buttons`, `otherElements`, or `cells`) depends on the surrounding
         accessibility wrapping — resolving through `descendants(matching: .any)` is
         what reliably matches in every iOS version instead of hard-coding one.
         */
        qrRow = app.descendants(matching: .any)
            .matching(identifier: FraudWarningAccessibilityIdentifiers.ibanSelectionRowQR.rawValue)
            .firstMatch
        printedRow = app.descendants(matching: .any)
            .matching(identifier: FraudWarningAccessibilityIdentifiers.ibanSelectionRowPrinted(at: 0))
            .firstMatch
        continueButton = app.buttons[FraudWarningAccessibilityIdentifiers.ibanSelectionContinueButton.rawValue]
        validationError = app.staticTexts[FraudWarningAccessibilityIdentifiers.ibanSelectionValidation.rawValue]
    }

    /**
     Waits for the IBAN selection sheet to be fully presented — title and both
     IBAN rows.
     - Parameter timeout: Maximum time to wait for the sheet.
     - Returns: `true` when the title and both rows exist.
     */
    func waitForSheet(timeout: TimeInterval = 10) -> Bool {
        let deadline = Date(timeIntervalSinceNow: timeout)
        for element in [title, qrRow, printedRow] {
            let remaining = max(1, deadline.timeIntervalSinceNow)
            guard element.waitForExistence(timeout: remaining) else { return false }
        }
        return true
    }

    /**
     Waits for the IBAN selection sheet to disappear.
     - Parameter timeout: Maximum time to wait for the sheet to be gone.
     - Returns: `true` when the sheet title has disappeared.
     */
    func waitForSheetToDisappear(timeout: TimeInterval = 10) -> Bool {
        title.waitForNonExistence(timeout: timeout)
    }
}
