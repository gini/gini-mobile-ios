//
//  GiniImportPhotoFormatsUITests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest

/**
 Photo import through the camera screen's Files option, once per supported photo
 format: JPEG, PNG and GIF.

 Covers Xray PP-2967 (Import PDF/Images - Photo upload formats): on the camera
 screen the user taps Files, chooses to upload a photo from the gallery and selects
 a JPEG, PNG or GIF photo — the photo is uploaded successfully.

 Pre-condition: the gallery holds the three format fixtures, uploaded in this order
 by `Scripts/bs_run_import_upload.sh` (the gallery picks by recency):

 | Upload order | File | Gallery offset |
 |---|---|---|
 | 1st | `sepa_invoice.jpeg` | 2 |
 | 2nd | `sepa_invoice.png` | 1 |
 | 3rd | `sepa_invoice.gif` | 0 (most recent) |
 */
class GiniImportPhotoFormatsUITests: GiniBankSDKExampleUITests {

    /**
     Gallery offsets of the format fixtures — they must follow the upload order in
     `Scripts/bs_run_import_upload.sh`.
     */
    private enum GalleryOffset {
        static let gif = 0
        static let png = 1
        static let jpeg = 2
    }

    private enum Constants {
        /// The upload runs against the real backend; the Process button is enabled
        /// only once it has finished.
        static let uploadTimeout: TimeInterval = 30
        static let reviewScreenTimeout: TimeInterval = 10
    }

    /**
     PP-2967 with a JPEG photo: the photo is uploaded successfully.
     */
    func testGalleryUploadJPEGFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.jpeg,
                                               format: "JPEG")
    }

    /**
     PP-2967 with a PNG photo: the photo is uploaded successfully.
     */
    func testGalleryUploadPNGFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.png,
                                               format: "PNG")
    }

    /**
     PP-2967 with a GIF photo: the photo is uploaded successfully.
     */
    func testGalleryUploadGIFFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.gif,
                                               format: "GIF")
    }

    /**
     Runs the PP-2967 steps for one photo and asserts the upload succeeded.

     "Uploaded successfully" is asserted as the review screen showing the photo with
     an enabled Process button: with multipage enabled the SDK keeps Process disabled
     until the page upload has finished (`ReviewViewController.updateCollections`),
     and a failed upload or a rejected format leads to the error screen instead.
     - Parameters:
       - offset: Gallery offset of the photo, counted from the most recent one.
       - format: The photo format, used in failure messages.
     */
    private func uploadPhotoFromGalleryAndAssertSuccess(offset: Int,
                                                        format: String) {
        /// Open the "Scan Invoice" camera screen
        mainScreen.photoPaymentButton.tap()
        mainScreen.handleCameraPermission(answer: true)
        onboadingScreen.skipOnboardingScreens()
        /// Step 1: tap the Files option
        XCTAssertTrue(captureScreen.filesButton.waitForExistence(timeout: Constants.reviewScreenTimeout),
                      "Files option not found on the camera screen.")
        captureScreen.filesButton.tap()
        /// Step 2: choose photo upload — opens the photo gallery
        captureScreen.uploadPhotoButton.tap()
        mainScreen.handlePhotoPermission(answer: true)
        /// Step 3: select the photo in the given format
        uploadLatestPhotoFromGallery(offset: offset)
        /// Expected result: the photo is uploaded successfully
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: Constants.reviewScreenTimeout),
                      "Review screen did not appear after selecting the \(format) photo.")
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton,
                                                   timeout: Constants.uploadTimeout)
        XCTAssertFalse(errorScreen.enterManuallyButton.exists,
                       "Error screen shown after uploading the \(format) photo.")
    }
}
