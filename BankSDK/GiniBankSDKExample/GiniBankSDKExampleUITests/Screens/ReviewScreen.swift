//
//  ReviewScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest

class ReviewScreen {
    
    let app: XCUIApplication
    let reviewTitleText: XCUIElement
    let backButtonNavigation: XCUIElement
    let processButton: XCUIElement
    let deleteButton: XCUIElement
    let addPageButton: XCUIElement
    /** Page control under the page carousel; the SDK hides it while the document has one page. */
    let pageIndicator: XCUIElement

    init(app: XCUIApplication, locale: String) {
        self.app = app
        pageIndicator = app.pageIndicators.firstMatch
        
        switch locale {
        case "en":
            processButton = app.buttons["Process"]
            reviewTitleText = app.buttons["Review"]
            backButtonNavigation = app.navigationBars.buttons["Cancel"]
            deleteButton = app.buttons["Delete page"]
            addPageButton = app.buttons["Add pages"]
            
        case "de":
            processButton = app.buttons["Verarbeiten"]
            reviewTitleText = app.buttons["Übersicht"]
            backButtonNavigation = app.navigationBars.buttons["Abbrechen"]
            deleteButton = app.buttons["Seite löschen"]
            addPageButton = app.buttons["Seiten hinzufügen"]
        default:
            fatalError("Locale \(locale) is not supported")
        }
    }
    
    func waitForElementToBecomeEnabled(_ element: XCUIElement, timeout: TimeInterval = 10) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        let result = XCTWaiter().wait(for: [expectation], timeout: timeout)

        if result != .completed {
            XCTFail("\(element) did not become enabled within \(timeout) seconds")
        }
    }

    /**
     Waits until the review screen shows the given number of pages.

     Reads the page control's accessibility value ("page 1 of 2", "Seite 1 von 2"),
     which ends with the total page count in every language — so the check needs no
     localised string. The page control only exists from two pages on.
     - Parameters:
       - expectedCount: The total number of pages, at least 2.
       - timeout: Seconds to wait for the page control to report that count.
     */
    func assertPageCount(_ expectedCount: Int,
                         timeout: TimeInterval = 10) {
        let predicate = NSPredicate(format: "value ENDSWITH %@",
                                    " \(expectedCount)")
        let expectation = XCTNSPredicateExpectation(predicate: predicate,
                                                    object: pageIndicator)
        let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
        XCTAssertEqual(result,
                       .completed,
                       "Review screen should show \(expectedCount) pages; page control value is '\(pageIndicator.value ?? "none")'.")
    }
}
