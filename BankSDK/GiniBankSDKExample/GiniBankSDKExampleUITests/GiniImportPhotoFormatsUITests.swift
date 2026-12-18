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

 Covers the Xray case "Import PDF/Images - Photo upload formats": on the camera
 screen the user taps Files, chooses to upload a photo from the gallery and selects
 a JPEG, PNG or GIF photo — the photo is uploaded successfully.

 Pre-condition: the gallery holds the three format fixtures, uploaded in this order
 by `Scripts/bs_run_import_upload.sh` (the gallery picks by recency). The format of
 each test follows from this upload order — nothing on screen shows a photo's file
 format, so keep the scripts' media order and `GalleryOffset` in sync:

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
        /** `sepa_invoice.gif`, uploaded last. */
        static let gif = 0
        /** `sepa_invoice.png`, uploaded second. */
        static let png = 1
        /** `sepa_invoice.jpeg`, uploaded first. */
        static let jpeg = 2
    }

    /**
     Timeouts of the upload flow.
     */
    private enum Constants {
        /** The upload runs against the real backend; Process is enabled only once it has finished. */
        static let uploadTimeout: TimeInterval = 30
        /** Camera or review screen appearing after a tap. */
        static let screenTimeout: TimeInterval = 10
    }

    /**
     Photo upload with a JPEG photo: the photo is uploaded successfully.
     */
    func testGalleryUploadJPEGFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.jpeg,
                                               format: "JPEG")
    }

    /**
     Photo upload with a PNG photo: the photo is uploaded successfully.
     */
    func testGalleryUploadPNGFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.png,
                                               format: "PNG")
    }

    /**
     Photo upload with a GIF photo: the photo is uploaded successfully.
     */
    func testGalleryUploadGIFFormat() {
        uploadPhotoFromGalleryAndAssertSuccess(offset: GalleryOffset.gif,
                                               format: "GIF")
    }

    /**
     Runs the photo upload steps for one photo and asserts the upload succeeded.

     "Uploaded successfully" is asserted as the review screen showing the photo with
     an enabled Process button: with multipage enabled the SDK keeps Process disabled
     until every page upload has finished (`ReviewViewController.updateCollections`),
     so a failed upload leaves it disabled and the wait fails.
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
        XCTAssertTrue(captureScreen.filesButton.waitForExistence(timeout: Constants.screenTimeout),
                      "Files option not found on the camera screen.")
        captureScreen.filesButton.tap()
        /// Step 2: choose photo upload — opens the photo gallery
        captureScreen.uploadPhotoButton.tap()
        mainScreen.handlePhotoPermission(answer: true)
        /// Step 3: select the photo in the given format
        uploadLatestPhotoFromGallery(offset: offset)
        /// Expected result: the photo is uploaded successfully
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: Constants.screenTimeout),
                      "Review screen did not appear after selecting the \(format) photo.")
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton,
                                                   timeout: Constants.uploadTimeout)
    }
}
