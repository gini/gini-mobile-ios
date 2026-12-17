//
//  GiniCreditNoteLandscapeDarkUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Appearance/orientation variant of the "Proceed anyway" case: runs the journey once with the
 device in dark mode and landscape. Light + portrait is covered by
 `GiniCreditNoteScreenUITests.testCreditNoteWarningProceedAnywayShowsExtractions`.

 Real backend — same preconditions as `GiniCreditNoteScreenUITests` (the `credit_note`
 fixture is classified as a credit note and the backend flag `creditNoteHintEnabled` is on).

 Dark mode and orientation are device-wide settings, so this class resets both in
 `tearDownWithError()`; otherwise they would leak into every later test of the same
 single-runner session. Visual correctness (contrast, clipping) stays a human check on the
 attached screenshot.
 */
class GiniCreditNoteLandscapeDarkUITests: GiniBankSDKExampleUITests {

    private enum Constants {
        static let dialogTimeout: TimeInterval = 15
        /**
         Upper bound for scrolling the sheet until "Proceed anyway" is on screen.
         */
        static let maxSheetSwipes = 3
    }

    override func tearDownWithError() throws {
    #if !targetEnvironment(simulator)
        /// Keep the dark/landscape end state for failed runs — the base class screenshot
        /// is taken only after the reset below.
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "credit-note-dark-landscape-end-state"
        attachment.lifetime = .deleteOnSuccess
        add(attachment)
    #endif // !targetEnvironment(simulator)
        /// Reset on simulator too — both are device-wide settings.
        XCUIDevice.shared.appearance = .light
        XCUIDevice.shared.orientation = .portrait
        try super.tearDownWithError()
    }

    /**
     Taps "Proceed anyway", scrolling the sheet first when the button sits below the fold —
     the sheet's content scrolls when it does not fit, which is likely in landscape.
     */
    private func tapProceedAnywayScrollingIfNeeded() {
        let proceedAnywayButton = creditNoteWarningScreen.proceedAnywayButton
        var swipeCount = 0
        while !proceedAnywayButton.isHittable && swipeCount < Constants.maxSheetSwipes {
            app.swipeUp()
            swipeCount += 1
        }
        proceedAnywayButton.tap()
    }

    func testCreditNoteWarningProceedAnywayInDarkLandscape() {
        /// Switch the device to dark mode and landscape
        XCUIDevice.shared.appearance = .dark
        XCUIDevice.shared.orientation = .landscapeLeft
        /// Fail loudly if the rotation was refused, before any upload step runs.
        XCTAssertTrue(XCUIDevice.shared.orientation.isLandscape,
                      "Device did not rotate to landscape — check the device orientation lock and Info.plist UISupportedInterfaceOrientations.")
        /// Upload the credit note and wait for analysis
        uploadDocumentViaFilesAndAwaitAnalysis(fileName: TestFixtures.Files.creditNote)
        /// Assert the warning sheet appeared with its title and both buttons
        XCTAssertTrue(creditNoteWarningScreen.waitForDialog(timeout: Constants.dialogTimeout),
                      "Credit Note Warning sheet did not appear in dark mode and landscape.")
        attachScreenshot(named: "credit-note-warning-dark-landscape")
        /// Proceed despite the warning
        tapProceedAnywayScrollingIfNeeded()
        passTransactionDocsAlertAndAssertSummary()
        /// The amount must be stripped from a credit note result
        let amountValue = transactionSummaryScreen.extractionValue(named: "amountToPay")
        XCTAssertTrue(amountValue.isEmpty,
                      "Expected amountToPay to be empty for a credit note, got '\(amountValue)'.")
    }
}
