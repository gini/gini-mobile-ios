//
//  FraudWarningScreen.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Page object for the fraud prevention warning (SwiftUI `FraudWarningView`
 hosted in a bottom sheet over the Analysis screen) — covers all three
 variants: QR-vs-printed IBAN, IBAN country mismatch, and the combined form.

 Elements are matched by accessibility identifier (see
 `FraudWarningAccessibilityIdentifiers`) so the page object is locale-free.
 The variant is derived from the title static text at runtime via
 `waitForWarning(timeout:)`.
 */
class FraudWarningScreen {

    let app: XCUIApplication
    let title: XCUIElement
    let body: XCUIElement
    let cancelTransferButton: XCUIElement
    let proceedAnywayButton: XCUIElement
    let protectMyselfExpandable: XCUIElement

    init(app: XCUIApplication) {
        self.app = app
        title = app.staticTexts[FraudWarningAccessibilityIdentifiers.title.rawValue]
        body = app.staticTexts[FraudWarningAccessibilityIdentifiers.body.rawValue]
        cancelTransferButton = app.buttons[FraudWarningAccessibilityIdentifiers.cancelButton.rawValue]
        proceedAnywayButton = app.buttons[FraudWarningAccessibilityIdentifiers.proceedButton.rawValue]
        /// `GiniExpandableInfoView` surfaces as a generic element whose accessibility
        /// type depends on the containing stack and iOS version — resolve through
        /// `descendants(matching: .any)` instead of pinning a single query type.
        protectMyselfExpandable = app.descendants(matching: .any)
            .matching(identifier: FraudWarningAccessibilityIdentifiers.protectMyselfExpandable.rawValue)
            .firstMatch
    }

    /**
     Waits for the warning sheet to be fully presented — title and both buttons.
     The timeout is a shared budget across all three waits, so a title that
     appears late still leaves the buttons time to finish animating in
     (minimum 1 s each).
     - Parameter timeout: Maximum time to wait for the sheet to appear.
     - Returns: `true` when the title and both buttons exist.
     */
    func waitForWarning(timeout: TimeInterval = 30) -> Bool {
        let deadline = Date(timeIntervalSinceNow: timeout)
        for element in [title, cancelTransferButton, proceedAnywayButton] {
            let remaining = max(1, deadline.timeIntervalSinceNow)
            guard element.waitForExistence(timeout: remaining) else { return false }
        }
        return true
    }

    /**
     Waits for the warning sheet to disappear.
     - Parameter timeout: Maximum time to wait for the sheet to be gone.
     - Returns: `true` when the warning title has disappeared.
     */
    func waitForWarningToDisappear(timeout: TimeInterval = 10) -> Bool {
        title.waitForNonExistence(timeout: timeout)
    }

    /**
     Resolved label text of the warning title (used by tests that want to
     assert which variant was presented without hard-coding localized text).
     */
    func titleLabel() -> String {
        (title.value as? String) ?? title.label
    }
}
