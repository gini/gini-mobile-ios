//
//  MainScreen.swift
//
//  Copyright © 2024 Gini GmbH. All rights reserved.
//


import Foundation
import XCTest
import GiniCaptureSDK

class MainScreen {
    
    let app: XCUIApplication
    let configurationButton: XCUIElement
    let photoPaymentButton: XCUIElement
    let cameraIconButton: XCUIElement
    let deleteButton: XCUIElement
    let sendFeedbackButton: XCUIElement
    let onMyPhoneButton: XCUIElement
    let onMyPhoneText: XCUIElement
    let browseButton: XCUIElement

    init(app: XCUIApplication, locale: String) {
        self.app = app

        switch locale {
        case "en":
            deleteButton = app.buttons["Delete"]
            sendFeedbackButton = app.navigationBars.buttons["Done"]
            onMyPhoneButton = app.buttons["On My iPhone"].firstMatch
            onMyPhoneText   = app.staticTexts["On My iPhone"].firstMatch
            browseButton    = app.buttons["Browse"].firstMatch
        case "de":
            deleteButton = app.buttons["Löschen"]
            sendFeedbackButton = app.navigationBars.buttons["Done"]
            onMyPhoneButton = app.buttons["Auf meinem iPhone"].firstMatch
            onMyPhoneText   = app.staticTexts["Auf meinem iPhone"].firstMatch
            browseButton    = app.buttons["Durchsuchen"].firstMatch
        default:
            fatalError("Locale \(locale) is not supported")
        }
        
        photoPaymentButton = app.buttons[MainScreenAccessibilityIdentifiers.photoPaymentButton.rawValue]
        cameraIconButton = app.buttons[MainScreenAccessibilityIdentifiers.cameraIconButton.rawValue]
        configurationButton = app.buttons[MainScreenAccessibilityIdentifiers.settingsButton.rawValue]
    }
    
    /*
     This method won't work if identifiers  are accessed outside the function scope in future replace with addUIInterruptionMonitor(withDescription:handler:)
     */
    public func handleCameraPermission(answer: Bool) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let _ = springboard.waitForExistence(timeout: 5)
        let allowButton = springboard.buttons["Allow"]
        let allowButtonDE = springboard.buttons["OK"]
        let dontAllowButton = springboard.buttons["Don’t Allow"]          //U+2019 (iOS < 26)
        let dontAllowButtonStraight = springboard.buttons["Don't Allow"]  //U+0027 (iOS 26+)
        let dontAllowButtonDE = springboard.buttons["Nicht erlauben"]
        let buttonToTap: XCUIElement

        if answer, allowButton.waitForExistence(timeout: 3) {
            buttonToTap = allowButton
        } else if answer, allowButtonDE.waitForExistence(timeout: 3) {
            buttonToTap = allowButtonDE
        } else if answer {
            buttonToTap = allowButton
        } else if dontAllowButton.waitForExistence(timeout: 3) {
            buttonToTap = dontAllowButton
        } else if dontAllowButtonStraight.waitForExistence(timeout: 3) {
            buttonToTap = dontAllowButtonStraight
        } else if dontAllowButtonDE.waitForExistence(timeout: 3) {
            buttonToTap = dontAllowButtonDE
        } else {
            buttonToTap = dontAllowButton
        }

        if buttonToTap.exists {
            buttonToTap.tap()
        }
        
//        XCUIDevice.shared.orientation = .landscapeLeft
        
    }

    /*
     This method doesn't work if identifiers outside func
     in future replace with addUIInterruptionMonitor(withDescription:handler:)
     */
    public func handlePhotoPermission(answer: Bool) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        /// The full-access button title varies by iOS version:
        /// iOS 17+ "Allow Full Access", iOS 15/16 "Allow Access to All Photos".
        let allowTitles = ["Allow Full Access",
                           "Allow Access to All Photos",
                           "Zugriff auf alle Fotos erlauben"]
        let allowButton = springboard.buttons
            .matching(NSPredicate(format: "label IN %@", allowTitles)).firstMatch
        /// "Don't Allow" uses U+2019 on iOS < 26 and U+0027 on iOS 26+.
        let dontAllowTitles = ["Don’t Allow", "Don't Allow", "Nicht erlauben"]
        let dontAllowButton = springboard.buttons
            .matching(NSPredicate(format: "label IN %@", dontAllowTitles)).firstMatch

        let buttonToTap = answer ? allowButton : dontAllowButton
        /// Wait for the dialog to actually appear; it may legitimately be absent when
        /// the permission was already granted in a previous launch.
        if buttonToTap.waitForExistence(timeout: 5), buttonToTap.isHittable {
            buttonToTap.tap()
        }
    }

    func swipeToElement(element: XCUIElement, direction: String) {
        var swipeCount = 0
        let maxSwipes = 5
        sleep(1) // Pause until all elements loaded
        while !element.isHittable {
            
            if swipeCount >= maxSwipes {
                XCTFail("Failed to find the element after \(maxSwipes) swipes.")
                break
            }

            switch direction.lowercased() {
            case "up":
                app.swipeUp()
            case "down":
                app.swipeDown()
            case "left":
                app.swipeLeft()
            case "right":
                app.swipeRight()
            default:
                XCTFail("Invalid swipe direction. Use 'up', 'down', 'left', or 'right'.")
                return
            }
            
            swipeCount += 1
            sleep(1) // Pause between swipes to allow UI to update
        }
    }

    func handleConfigurationSetting(element: XCUIElement, enabled: Bool) {
        let currentValue = element.value as? String
        if (enabled && currentValue == "0") || (!enabled && currentValue == "1") {
            element.tap()
        }
    }
    
    func tapSwitchNextToTextElement(text: String, enabled: Bool) {
        // Locate the cell containing the specified text element
        let cell = app.cells.containing(.staticText, identifier: text).element
        XCTAssertTrue(cell.exists, "Cell containing text '\(text)' does not exist")
        // Locate the switch within the found cell
        let switchElement = cell.switches.element
        XCTAssertTrue(switchElement.exists, "Switch next to text '\(text)' does not exist")
        // Scroll to switch
        switchElement.tap()
        // Tap the switch
        handleConfigurationSetting(element: switchElement,enabled: enabled)
        
    }
    
    /**
     Clears a text field's content, leaving the field focused so callers can type
     the replacement text directly. Focuses the field with a tap, moves the cursor
     to the end of the text, then deletes the current value — the previous
     long-press approach opened the edit context menu and lost keyboard focus.
     - Parameters:
       - element: The text field to clear.
     */
    func clearInputField(element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Text field to clear not found")
        guard let stringValue = element.value as? String else {
            XCTFail("Tried to clear non string value")
            return
        }
        /// Focus the field, then place the cursor after the last character.
        element.tap()
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        guard !stringValue.isEmpty else { return }
        let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: stringValue.count)
        element.typeText(deleteString)
    }
    
    func tapFileWithName(fileName: String) {
        // If the picker opened in Recents/grid view, tap Browse to reach the sidebar.
        if browseButton.waitForExistence(timeout: 3) {
            browseButton.tap()
        }

        // Navigate to On My iPhone.
        _ = onMyPhoneButton.waitForExistence(timeout: 5) || onMyPhoneText.waitForExistence(timeout: 5)
        if onMyPhoneButton.exists {
            onMyPhoneButton.tap()
        } else if onMyPhoneText.exists {
            onMyPhoneText.tap()
        }

        // Open the app folder.
        let appFolder = app.staticTexts["GiniBankSDKExample"].firstMatch
        XCTAssertTrue(appFolder.waitForExistence(timeout: 5),
                      "GiniBankSDKExample folder not found. Ensure PDFs exist in GiniBankSDKExampleUITests/TestSamples/TestSamplesForBS.")
        appFolder.tap()

        sleep(1)

        // Cells must be tried before staticTexts: tapping a staticText (the filename label)
        // in the Files picker opens a full-screen preview and stays in Files app.
        // Tapping the cell row properly selects the file for the document picker.
        func findFileElement() -> XCUIElement? {
            let byCell = app.cells.matching(NSPredicate(format: "label CONTAINS[c] %@", fileName)).firstMatch
            if byCell.exists { return byCell }

            let byStaticText = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", fileName)).firstMatch
            if byStaticText.exists { return byStaticText }

            let byButton = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", fileName)).firstMatch
            if byButton.exists { return byButton }

            return nil
        }

        var swipeAttempts = 0
        while findFileElement() == nil && swipeAttempts < 5 {
            app.swipeUp()
            swipeAttempts += 1
            sleep(1)
        }

        guard let fileElement = findFileElement() else {
            XCTFail("File '\(fileName)' not found. Ensure it exists in GiniBankSDKExampleUITests/TestSamples/TestSamplesForBS.")
            return
        }

        fileElement.tap()

        // After selecting a file from a folder in "On My iPhone", the document picker
        // shows an "Open" button in the navigation bar to confirm the selection.
        // Tap it here so callers do not need a separate openGalleryButton.tap() call.
        let openButton = app.buttons["Open"].firstMatch
        let openButtonDE = app.buttons["Öffnen"].firstMatch
        if openButton.waitForExistence(timeout: 3) {
            openButton.tap()
        } else if openButtonDE.waitForExistence(timeout: 1) {
            openButtonDE.tap()
        }
    }
    
    /// Navigates the document picker to the BrowserStack-supplied `Custom_Files` folder and taps the file.
    ///
    /// BrowserStack places non-media files directly at:
    /// **Browse → Custom_Files → <file>**
    ///
    /// - Parameter fileName: File name without extension (matched with CONTAINS[c]).
    func tapFileWithNameFromBSCustomFiles(fileName: String) {
        let customFilesFolder = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'Custom_Files'")).firstMatch

        // Only tap Browse if Custom_Files is not already visible (i.e. we're still on Recents).
        if !customFilesFolder.exists {
            let browseButton = app.buttons["Browse"].firstMatch
            if browseButton.waitForExistence(timeout: 3) {
                browseButton.tap()
            }
        }

        XCTAssertTrue(customFilesFolder.waitForExistence(timeout: 5), "Custom_Files folder not found — ensure the file was uploaded via BrowserStack before running the test")
        customFilesFolder.tap()

        // Tap the target file
        let fileElement = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", fileName)).firstMatch
        XCTAssertTrue(fileElement.waitForExistence(timeout: 5), "File '\(fileName)' not found in Custom_Files folder")
        fileElement.tap()
    }

    /**
     Picks a file by name from the document picker, automatically routing to BrowserStack's
     `Custom_Files` folder when running on BrowserStack, or to Recents when running locally.
     - Parameters:
       - fileName: File name without extension (matched with CONTAINS[c]).
     */
    func tapFileFromBestAvailableSource(fileName: String) {
        let customFilesAny = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'Custom_Files'")).firstMatch

        // Check if Custom_Files is already visible before tapping Browse.
        // When the Files picker opens on the Browse locations screen (not Recents), Custom_Files
        // is already in the list — tapping Browse again navigates to a different level and breaks detection.
        if !customFilesAny.waitForExistence(timeout: 3) {
            let browseButton = app.buttons["Browse"].firstMatch
            if browseButton.waitForExistence(timeout: 3) {
                browseButton.tap()
                sleep(5) // Give the Files app time to render the Browse location list (BrowserStack can be slow)
            }
        }

        // On iOS 15/16 the picker's Browse level shows only the locations list —
        // Custom_Files lives under "On My iPhone" there instead of at the top level.
        if !customFilesAny.waitForExistence(timeout: 15) {
            _ = onMyPhoneButton.waitForExistence(timeout: 3) || onMyPhoneText.waitForExistence(timeout: 2)
            if onMyPhoneButton.exists {
                onMyPhoneButton.tap()
            } else if onMyPhoneText.exists {
                onMyPhoneText.tap()
            }
        }

        if customFilesAny.waitForExistence(timeout: 5) {
            // BrowserStack: Custom_Files is visible — navigate into it and pick the file.
            tapFileWithNameFromBSCustomFiles(fileName: fileName)
        } else {
            // Local: fall back to Recents-based lookup.
            tapFileWithName(fileName: fileName)
        }
    }

    func assertTextIsDisplayedInAnyStaticText(expectedText: String) {
        
        // Get all static text elements
        let staticTexts = app.staticTexts.allElementsBoundByIndex
        // Iterate through all static text elements
        for staticText in staticTexts {
            if let labelValue = staticText.label as String?, labelValue.contains(expectedText) {
                XCTAssertTrue(labelValue.contains(expectedText),
                             "The text '\(expectedText)' was found in static text '\(labelValue)'")
                return // Exit the function as the expected text was found
            }
        }
        // If the text was not found in any static text element
        XCTFail("The text '\(expectedText)' was not found in any static text element.")
    }

    /**
     Asserts that the system camera permission dialog is shown, then answers it.

     Unlike `handleCameraPermission(answer:)`, which taps only if the dialog happens to
     exist, a missing dialog fails the test here. Use it in tests that cover the
     permission dialog itself (Xray PP-2950, PP-2951).

     The dialog is owned by SpringBoard, so it carries no app accessibility identifiers;
     its buttons are matched by their system titles. "Don't Allow" uses U+2019 before
     iOS 26 and U+0027 from iOS 26 on.
     - Parameters:
       - allow: `true` grants camera access, `false` denies it.
     */
    func answerCameraPermissionDialog(allow: Bool) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let permissionDialog = springboard.alerts.firstMatch
        XCTAssertTrue(permissionDialog.waitForExistence(timeout: 10),
                      "Camera permission dialog did not appear")

        let allowTitles = ["Allow", "OK"]
        let dontAllowTitles = ["Don’t Allow", "Don't Allow", "Nicht erlauben"]
        let allowButton = permissionDialog.buttons
            .matching(NSPredicate(format: "label IN %@", allowTitles)).firstMatch
        let dontAllowButton = permissionDialog.buttons
            .matching(NSPredicate(format: "label IN %@", dontAllowTitles)).firstMatch
        /// Both answers must be offered — this is what makes the alert a permission request.
        XCTAssertTrue(allowButton.waitForExistence(timeout: 3),
                      "Camera permission dialog has no allow button")
        XCTAssertTrue(dontAllowButton.waitForExistence(timeout: 3),
                      "Camera permission dialog has no \"Don't Allow\" button")

        (allow ? allowButton : dontAllowButton).tap()
        XCTAssertTrue(permissionDialog.waitForNonExistence(timeout: 5),
                      "Camera permission dialog did not close after answering it")
    }
}

