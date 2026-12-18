//
//  GiniReviewScreenUITests.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//

import Foundation
import XCTest
import BrowserStackTestHelper


class GiniReviewScreenUITests: GiniBankSDKExampleUITests {
    /*
     To launch these tests and closely mimic real user behavior
     Please upload to device:
        "test_image" PDF/PNG file with invoice
     */

    // PDF file needed
    func manualTestAddPageButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload Files button
        captureScreen.uploadFilesButton.tap()
        //Tap Skonto document
        mainScreen.tapFileWithName(fileName: TestFixtures.Files.testImage)
        //Tap Open button
        captureScreen.openGalleryButton.tap()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        //Tap Add page button
        reviewScreen.addPageButton.tap()
        //Assert that Capture button is displayed
        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 5))
    }
    
    func manualTestProcessButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload Files button
        captureScreen.uploadFilesButton.tap()
        //Tap Skonto document
        mainScreen.tapFileWithName(fileName: TestFixtures.Files.testImage)
        //Tap Open button
        captureScreen.openGalleryButton.tap()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton)
        //Tap Process button
        reviewScreen.processButton.tap()
        //Tap Only for this transaction
        XCTAssertTrue(transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5))
        transactionDocsScreen.onlyForThisTransaction.tap()
        //Assert that Capture button is displayed
        XCTAssertTrue(mainScreen.sendFeedbackButton.waitForExistence(timeout: 5))
    }
    
    func manualTestCancelButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload Files button
        captureScreen.uploadFilesButton.tap()
        //Tap Skonto document
        mainScreen.tapFileWithName(fileName: TestFixtures.Files.testImage)
        //Tap Open button
        captureScreen.openGalleryButton.tap()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        //Tap Cancel button
        reviewScreen.backButtonNavigation.tap()
        //Assert Photopayment button is displayed
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }
    
    /// No bottom-navigation view may render on the review screen.
    /// Manual test — mirrors `manualTestProcessButton`'s setup because it
    /// requires the same PDF upload precondition documented at the top of
    /// this suite.
    func manualTestReviewScreenHasNoBottomNavigationRendered() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload Files button
        captureScreen.uploadFilesButton.tap()
        //Tap Skonto document
        mainScreen.tapFileWithName(fileName: TestFixtures.Files.testImage)
        //Tap Open button
        captureScreen.openGalleryButton.tap()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))

        //Assert no bottom-navigation view rendered
        let bottomNavPredicate = NSPredicate(format:
            "identifier CONTAINS[c] 'bottomNav' OR label CONTAINS[c] 'BottomNavigation'")
        XCTAssertEqual(app.otherElements.matching(bottomNavPredicate).count,
                       0,
                       "No bottom-navigation view may render on the review screen")
    }

    func manualTestDeleteButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        //Tap Files button
        captureScreen.filesButton.tap()
        //Tap Upload Files button
        captureScreen.uploadFilesButton.tap()
        //Tap Skonto document
        mainScreen.tapFileWithName(fileName: TestFixtures.Files.testImage)
        //Tap Open button
        captureScreen.openGalleryButton.tap()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        //Tap Process button
        reviewScreen.deleteButton.tap()
        //Assert that Capture button is displayed
        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 5))
    }

    // MARK: BrowserStack testing methods
    // PNG file needed

    private func accessLatestPhotoFromGallery() {
        captureScreen.filesButton.tap()
        captureScreen.uploadPhotoButton.tap()
        mainScreen.handlePhotoPermission(answer: true)
        uploadLatestPhotoFromGallery()
    }

    /**
     Adding pages from the review screen opens the "Scan invoice" camera screen,
     where both capture and upload add a page to the document.

     Covers the Xray case "Review Screen - Add more pages":
     1. Upload an image — the review screen shows it.
     2. Tap "+" (Add pages) — the camera screen opens with both the capture button
        and the Files (upload) button.
     3. Capture a page — back on the review screen, the document has 2 pages.
     4. Tap "+" again and upload a photo via Files — the document has 3 pages and
        Process is enabled once every page has been uploaded.

     Pre-condition (BrowserStack smoke_screens build — `Scripts/bs_run_smoke_screens.sh`
     and the `smoke_screens_<v>` scenario in `Scripts/bs_run_all.sh`): `test_image.png`
     is in the gallery, and camera image injection is enabled with
     `Photopayment_Invoice1.png` in `cameraInjectionMedia` — a capture without an
     injected image is not a usable invoice page on BrowserStack devices.
     */
    func testAddPageButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        /// Step 1: upload an image
        accessLatestPhotoFromGallery()
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: AddPagesTimeout.screen),
                      "Review screen did not appear after uploading the image.")
        /// Step 2: tap "+" — the camera screen offers both capture and upload
        reviewScreen.addPageButton.tap()
        assertBecomesHittable(captureScreen.captureButton,
                              "Capture button is not tappable on the add-pages camera screen.")
        assertBecomesHittable(captureScreen.filesButton,
                              "Files (upload) button is not tappable on the add-pages camera screen.")
        /// Capture a page with the injected invoice image
        injectCameraImage(named: TestFixtures.Camera.ppInvoice)
        captureScreen.captureButton.tap()
        XCTAssertTrue(reviewScreen.addPageButton.waitForExistence(timeout: AddPagesTimeout.returnToReview),
                      "Review screen did not reappear after capturing a page.")
        reviewScreen.assertPageCount(2)
        /// Upload a page via Files on the add-pages camera screen
        reviewScreen.addPageButton.tap()
        assertBecomesHittable(captureScreen.filesButton,
                              "Files (upload) button is not tappable after tapping Add pages again.")
        accessLatestPhotoFromGallery()
        XCTAssertTrue(reviewScreen.addPageButton.waitForExistence(timeout: AddPagesTimeout.returnToReview),
                      "Review screen did not reappear after uploading a page.")
        reviewScreen.assertPageCount(3)
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton,
                                                   timeout: AddPagesTimeout.upload)
    }

    /**
     Timeouts of `testAddPageButton`.
     */
    private enum AddPagesTimeout {
        /** Review or camera screen appearing after a tap. */
        static let screen: TimeInterval = 10
        /** Return to the review screen after a capture or an upload. */
        static let returnToReview: TimeInterval = 15
        /** Real-backend upload of all pages — Process is enabled only when it is done. */
        static let upload: TimeInterval = 30
        /** BrowserStack camera image injection. */
        static let injection: TimeInterval = 30
    }

    /**
     Waits until the element is hittable — not only present — so a push transition
     that still covers it cannot fail the check spuriously.
     - Parameters:
       - element: The element to wait for.
       - message: Failure message when it does not become hittable in time.
     */
    private func assertBecomesHittable(_ element: XCUIElement,
                                       _ message: String) {
        let predicate = NSPredicate(format: "exists == true AND isHittable == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate,
                                                    object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation],
                                        timeout: AddPagesTimeout.screen),
                       .completed,
                       message)
    }

    /**
     Feeds an image to the device camera through BrowserStack camera injection,
     so the next capture yields that image. Fails the test when BrowserStack
     reports that the injection did not succeed, e.g. when the image is missing
     from the build's `cameraInjectionMedia`.
     - Parameters:
       - imageName: File name of an image in the build's `cameraInjectionMedia`.
     */
    private func injectCameraImage(named imageName: String) {
        let injector: InjectorProtocol = InjectorFactory.createInstance()
        let injected = expectation(description: "camera injection of \(imageName) complete")
        var response: TestHelperResponse?
        injector.injectImage(imageName: imageName) { result in
            response = result
            injected.fulfill()
        }
        wait(for: [injected],
             timeout: AddPagesTimeout.injection)
        XCTAssertTrue(response?.isSuccess ?? false,
                      "Camera injection of \(imageName) failed: \(response?.message ?? "no response").")
    }

    func testProcessButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        accessLatestPhotoFromGallery()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        reviewScreen.waitForElementToBecomeEnabled(reviewScreen.processButton)
        //Tap Process button
        reviewScreen.processButton.tap()
        //Tap Only for this transaction
        XCTAssertTrue(transactionDocsScreen.onlyForThisTransaction.waitForExistence(timeout: 5))
        transactionDocsScreen.onlyForThisTransaction.tap()
        //Assert that Capture button is displayed
        XCTAssertTrue(mainScreen.sendFeedbackButton.waitForExistence(timeout: 5))
    }

    func testCancelButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        accessLatestPhotoFromGallery()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        //Tap Cancel button
        reviewScreen.backButtonNavigation.tap()
        //Assert Photopayment button is displayed
        XCTAssertTrue(mainScreen.photoPaymentButton.waitForExistence(timeout: 5))
    }

    func testDeleteButton() {
        //Tap Photopayment button
        mainScreen.photoPaymentButton.tap()
        //Handle Camera access pop up
        mainScreen.handleCameraPermission(answer: true)
        //Skip onboarding
        onboadingScreen.skipOnboardingScreens()
        accessLatestPhotoFromGallery()
        //Assert that Proceed button is displayed
        XCTAssertTrue(reviewScreen.processButton.waitForExistence(timeout: 10))
        //Tap Process button
        reviewScreen.deleteButton.tap()
        //Assert that Capture button is displayed
        XCTAssertTrue(captureScreen.captureButton.waitForExistence(timeout: 5))
    }
}
