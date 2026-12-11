//
//  GiniCreditNoteScanFlagOnUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Control for `GiniCreditNoteScanFlagOffUITests`: with the SDK credit note hint flag ON (the
 default), a credit note scanned with the camera shows the Credit Note Warning.

 The flag-off scan test asserts the warning is absent, which is also true when the backend
 does not classify the camera frame as a credit note. This test fails in that situation, so
 a green flag-off result is only meaningful while this one is green too.

 Real backend, default launch arguments. The camera frame is injected by BrowserStack, so
 the build must enable camera image injection and carry `credit_note.png` in
 `cameraInjectionMedia` (see `Scripts/bs_run_credit_note.sh`).

 Preconditions:
 - The Gini backend classifies the scanned `credit_note.png` as a credit note.
 - The backend client configuration flag `creditNoteHintEnabled` is on for the test client.
 */
class GiniCreditNoteScanFlagOnUITests: GiniBankSDKExampleUITests {

    private enum Constants {
        static let dialogTimeout: TimeInterval = 15
    }

    func testScannedCreditNoteShowsWarningWhenSdkFlagOn() throws {
        scanDocumentWithCameraAndAwaitAnalysis(imageName: TestFixtures.Camera.creditNote)
        /// Assert the warning sheet appeared with its title and both buttons
        XCTAssertTrue(creditNoteWarningScreen.waitForDialog(timeout: Constants.dialogTimeout),
                      "Credit Note Warning sheet did not appear for the scanned credit note — check that the backend classifies the injected image as a credit note and the backend flag is enabled.")
        attachScreenshot(named: "credit-note-scan-flag-on-warning")
    }
}
