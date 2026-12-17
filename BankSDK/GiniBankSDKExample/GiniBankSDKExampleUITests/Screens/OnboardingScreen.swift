//
//  OnboardingScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest

/**
 One visible text of an onboarding page, its title or its body text: the text, kept for
 failure messages and for the content checks, and the element that shows it.

 Matched by `label` only: the page's illustration carries the page title as its accessibility
 value, and a plain `staticTexts[text]` lookup could match both.

 The onboarding labels have no accessibility identifier in the SDK, so the lookup uses the
 localised copy (PP-4164 chose this over adding SDK identifiers; see the PR description).
 */
struct OnboardingPageText {
    let text: String
    let element: XCUIElement

    /**
     Creates one visible text of an onboarding page.
     - Parameters:
       - app: The app under test.
       - text: The visible text.
     */
    init(app: XCUIApplication,
         text: String) {
        self.text = text
        self.element = app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
    }
}

/**
 The content of one onboarding page: title, body text and illustration.

 The illustration has no label. The SDK sets the page title as its accessibility value
 (`OnboardingDataSource.configureCell`), so it is the element on the pages whose value is the
 title and whose label is not. The search runs over every element type inside the collection
 view that holds the page title, because the illustration carries both the image and the
 static text trait.
 */
struct OnboardingPageContent {
    let title: OnboardingPageText
    let description: OnboardingPageText
    let illustration: XCUIElement

    /**
     Creates the content of one onboarding page.
     - Parameters:
       - app: The app under test.
       - title: The visible page title.
       - description: The visible body text of the page.
     */
    init(app: XCUIApplication,
         title: String,
         description: String) {
        self.title = OnboardingPageText(app: app, text: title)
        self.description = OnboardingPageText(app: app, text: description)
        self.illustration = app.collectionViews.containing(.staticText, identifier: title).firstMatch
            .descendants(matching: .any)
            .matching(NSPredicate(format: "value == %@ AND label != %@", title, title))
            .firstMatch
    }
}

class OnboardingScreen {

    let app: XCUIApplication
    let nextButton: XCUIElement
    let skipButton: XCUIElement
    let getStartedButton: XCUIElement
    let getStartedTitle: String
    let flatPaperPage: OnboardingPageContent
    let goodLightingPage: OnboardingPageContent
    let multiPagesPage: OnboardingPageContent
    let qrCodePage: OnboardingPageContent

    var flatPaperTitle: OnboardingPageText { flatPaperPage.title }
    var goodLightingTitle: OnboardingPageText { goodLightingPage.title }
    var multiPagesTitle: OnboardingPageText { multiPagesPage.title }
    var qrCodeTitle: OnboardingPageText { qrCodePage.title }

    init(app: XCUIApplication, locale: String) {
        self.app = app
        /// A local, because a class cannot read its own stored properties before all are set.
        let getStartedText: String

        switch locale {
        case "en":
            nextButton = app.staticTexts["Next"]
            skipButton = app.navigationBars.buttons["Skip"]
            getStartedText = "Get Started"
            flatPaperPage = OnboardingPageContent(app: app,
                                                  title: "Flat paper within the frame",
                                                  description: "Ensure that the document is flat, and positioned within the frame")
            goodLightingPage = OnboardingPageContent(app: app,
                                                     title: "Good lighting",
                                                     description: "No flash and proper lighting leads to better results")
            multiPagesPage = OnboardingPageContent(app: app,
                                                   title: "Add multiple pages",
                                                   description: "It’s possible to scan an invoice with multiple pages")
            qrCodePage = OnboardingPageContent(app: app,
                                               title: "QR codes supported",
                                               description: "Besides invoices, QR codes are also supported")
        case "de":
            nextButton = app.staticTexts["Weiter"]
            skipButton = app.navigationBars.buttons["Überspringen"]
            getStartedText = "Los geht’s"
            flatPaperPage = OnboardingPageContent(app: app,
                                                  title: "Dokument flach ausrichten",
                                                  description: "Das Dokument muss flach liegen und sich innerhalb des Rahmens befinden")
            goodLightingPage = OnboardingPageContent(app: app,
                                                     title: "Gute Lichtverhältnisse",
                                                     description: "Kein Blitz und gutes Licht führt zu besseren Ergebnissen")
            multiPagesPage = OnboardingPageContent(app: app,
                                                   title: "Mehrere Seiten",
                                                   description: "Es ist möglich mehrere Seiten eines Dokuments zu scannen")
            qrCodePage = OnboardingPageContent(app: app,
                                               title: "QR-Codes scannen",
                                               description: "QR-Codes werden automatisch erkannt und analysiert")
        default:
            fatalError("Locale \(locale) is not supported")
        }
        getStartedTitle = getStartedText
        getStartedButton = app.buttons[getStartedText]
    }

    func skipOnboardingScreens() {
        /// waitForExistence instead of bare `exists`: right after launch/permission
        /// alerts the app is still settling, and a single-snapshot `exists` query can
        /// stall ("Timed out while evaluating UI query") or return a premature false
        /// that silently skips the tap.
        if skipButton.waitForExistence(timeout: 5) {
            skipButton.tap()
        }
    }

    /**
     Waits until the page with `title` is the page on screen (title exists and is hittable),
     and fails the test if it is not.
     - Parameters:
       - title: The title of the page to wait for.
       - timeout: The maximum wait in seconds. Defaults to `Constants.pageTimeout`.
       - file: The file reported on failure. Defaults to the caller's file.
       - line: The line reported on failure. Defaults to the caller's line.
     */
    func waitForPage(_ title: OnboardingPageText,
                     timeout: TimeInterval = Constants.pageTimeout,
                     file: StaticString = #filePath,
                     line: UInt = #line) {
        waitUntilShown(title.element,
                       name: "Onboarding page '\(title.text)'",
                       timeout: timeout,
                       file: file,
                       line: line)
    }

    /**
     Waits until `page` is the page on screen, then checks its title, its body text and its
     illustration. Each must exist and be hittable, which only the elements of the visible page
     are, and the illustration must have a non-empty frame.

     The body text is compared with the copy of the current language: the lookup matches the
     label exactly, so a reworded or missing text fails the check.
     - Parameters:
       - page: The page expected on screen.
       - file: The file reported on failure. Defaults to the caller's file.
       - line: The line reported on failure. Defaults to the caller's line.
     */
    func verifyPageContent(_ page: OnboardingPageContent,
                           file: StaticString = #filePath,
                           line: UInt = #line) {
        waitForPage(page.title, file: file, line: line)
        waitUntilShown(page.description.element,
                       name: "Body text '\(page.description.text)' of page '\(page.title.text)'",
                       timeout: Constants.pageTimeout,
                       file: file,
                       line: line)
        waitUntilShown(page.illustration,
                       name: "Illustration of page '\(page.title.text)'",
                       timeout: Constants.pageTimeout,
                       file: file,
                       line: line)
        XCTAssertFalse(page.illustration.frame.isEmpty,
                       "Illustration of page '\(page.title.text)' has an empty frame",
                       file: file,
                       line: line)
    }

    /**
     Checks the navigation controls of the page on screen.

     On every page but the last: Next in the lower half of the screen, Skip in the navigation bar
     on the right side, no Get Started. On the last page: a button titled Get Started in the lower
     half of the screen, no Skip and no Next.
     - Parameters:
       - isLastPage: Whether the page on screen is the last onboarding page.
       - file: The file reported on failure. Defaults to the caller's file.
       - line: The line reported on failure. Defaults to the caller's line.
     */
    func verifyNavigationControls(isLastPage: Bool,
                                  file: StaticString = #filePath,
                                  line: UInt = #line) {
        let screen = app.windows.firstMatch.frame
        let bottomButton = isLastPage ? getStartedButton : nextButton
        let bottomButtonName = isLastPage ? getStartedTitle : "Next"
        waitUntilShown(bottomButton,
                       name: "\(bottomButtonName) button",
                       timeout: Constants.pageTimeout,
                       file: file,
                       line: line)
        XCTAssertGreaterThan(bottomButton.frame.midY,
                             screen.midY,
                             "\(bottomButtonName) button is not at the bottom of the screen",
                             file: file,
                             line: line)
        if isLastPage {
            /// `getStartedButton` is looked up by its title, so finding it above already proves
            /// that the bottom button reads "Get Started"; the Next check below proves it changed.
            XCTAssertFalse(skipButton.exists,
                           "Skip button must not be shown on the last page",
                           file: file,
                           line: line)
            XCTAssertFalse(nextButton.exists,
                           "Next button must not be shown on the last page",
                           file: file,
                           line: line)
        } else {
            waitUntilShown(skipButton,
                           name: "Skip button",
                           timeout: Constants.pageTimeout,
                           file: file,
                           line: line)
            XCTAssertGreaterThan(skipButton.frame.midX,
                                 screen.midX,
                                 "Skip button is not in the top right corner",
                                 file: file,
                                 line: line)
            XCTAssertFalse(getStartedButton.exists,
                           "Get Started button must only be shown on the last page",
                           file: file,
                           line: line)
        }
    }

    /**
     Waits until `element` exists and is hittable, and fails the test if it does not.

     Also the check for the camera after the onboarding closes: the SDK presents the onboarding
     over the camera, so the capture button exists underneath it the whole time and only becomes
     hittable once the onboarding is gone.

     A page change is an animated collection-view scroll. The neighbour pages can exist in the
     accessibility tree while they are off screen, but an off-screen element is never hittable,
     so the wait needs both `exists` and `isHittable`.
     - Parameters:
       - element: The element to wait for.
       - name: The element's name in the failure message.
       - timeout: The maximum wait in seconds.
       - file: The file reported on failure. Defaults to the caller's file.
       - line: The line reported on failure. Defaults to the caller's line.
     */
    func waitUntilShown(_ element: XCUIElement,
                        name: String,
                        timeout: TimeInterval,
                        file: StaticString = #filePath,
                        line: UInt = #line) {
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isHittable == true"),
                                              object: element)
        let result = XCTWaiter().wait(for: [shown], timeout: timeout)
        if result != .completed {
            XCTFail("\(name) not shown within \(Int(timeout)) s",
                    file: file,
                    line: line)
        }
    }

    /**
     Taps Next and waits for the page with `title`.

     The SDK reads the current page only when the scroll animation ends, so a second Next tap
     during the animation would move to the same page again. Waiting for the next page first
     keeps every tap.
     - Parameters:
       - title: The title of the page that the Next tap opens.
       - file: The file reported on failure. Defaults to the caller's file.
       - line: The line reported on failure. Defaults to the caller's line.
     */
    func tapNextAndWaitFor(_ title: OnboardingPageText,
                           file: StaticString = #filePath,
                           line: UInt = #line) {
        nextButton.tap()
        waitForPage(title, file: file, line: line)
    }

    /**
     Taps Skip. Unlike `skipOnboardingScreens()`, a missing Skip button fails the test.
     */
    func tapSkip() {
        skipButton.tap()
    }

    /**
     Swipes on the pages, away from the screen edge where the navigation back gesture starts.
     */
    func swipeToNextPage() {
        app.collectionViews.firstMatch.swipeLeft()
    }

    /**
     Swipes back one page, like `swipeToNextPage()` away from the screen edge.
     */
    func swipeToPreviousPage() {
        app.collectionViews.firstMatch.swipeRight()
    }

    /**
     Timeouts for the onboarding waits.
     */
    enum Constants {
        /**
         The maximum wait, in seconds, for a page after a swipe or a Next tap.
         */
        static let pageTimeout: TimeInterval = 5
        /**
         The maximum wait, in seconds, for the first page. It also covers the modal presentation
         after the permission alert.
         */
        static let firstPageTimeout: TimeInterval = 10
        /**
         The maximum wait, in seconds, for the camera screen after the onboarding closes.
         */
        static let cameraTimeout: TimeInterval = 10
        /**
         How long, in seconds, the onboarding may take to appear over the camera before a test
         concludes that it is not shown. The SDK presents it modally once the camera screen is
         on screen, so a camera screen alone does not prove its absence.
         */
        static let absenceTimeout: TimeInterval = 3
    }
}
