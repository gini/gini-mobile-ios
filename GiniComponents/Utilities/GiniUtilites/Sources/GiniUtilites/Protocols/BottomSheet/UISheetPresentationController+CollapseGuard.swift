//
//  UISheetPresentationController+CollapseGuard.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

extension UISheetPresentationController {

    /**
     Identifier of the collapse-guard detent that `setSingleDetent(_:installsCollapseGuard:)` installs
     below the real detent on iOS 16 while VoiceOver is running.
     */
    static let collapseGuardDetentIdentifier = Detent.Identifier("giniCollapseGuard")

    /**
     Decides whether the collapse guard must be installed: only on iOS 16 and only while VoiceOver is
     running. The unchecked `detents[currentIndex - 1]` read that the guard works around lives in
     VoiceOver's sheet accessibility layer and was only reproduced on iOS 16 (PP-4141). Installing the
     guard anywhere else is harmful: iOS 27 (and iPadOS 18.7) shrinks a parent sheet whose `detents`
     hold two equal heights down to its child sheet's height, which hid the fraud warning behind the
     IBAN selection sheet (PP-4158).
     - Parameters:
       - isVoiceOverRunning: Whether VoiceOver is currently running. Defaults to
         `UIAccessibility.isVoiceOverRunning`; injectable for tests.
     - Returns: `true` when the runtime is iOS 16 and `isVoiceOverRunning` is `true`.
     */
    static func needsCollapseGuard(isVoiceOverRunning: Bool = UIAccessibility.isVoiceOverRunning) -> Bool {
        if #available(iOS 17, *) {
            return false
        }
        return isVoiceOverRunning
    }

    /**
     Installs `detent` as the sheet's only reachable height.
     Without the guard `detents` holds just `detent` and `selectedDetentIdentifier` is left untouched,
     exactly as before PP-4141. With the guard a custom detent that resolves to the same height as
     `detent` is placed first: VoiceOver's "collapse sheet" action (three-finger swipe up) reaches
     UIKit's private `-[UISheetPresentationControllerAccessibility _accessibilityCollapseSheet]`, which
     on iOS 16 reads `detents[currentIndex - 1]` without a bounds check and traps with
     "Array index out of range" on a single-element array. Collapsing lands on the guard, so the sheet
     does not move, and `selectedDetentIdentifier` is set to `detent` so the sheet opens on the real
     detent.
     - Parameters:
       - detent: The detent the sheet should rest on. When the guard is installed its resolved height
         drives the guard; when it is inactive in the resolution context the guard falls back to
         `maximumDetentValue`.
       - installsCollapseGuard: Whether to pair `detent` with the collapse guard. Defaults to
         `needsCollapseGuard()`, which is `true` only on iOS 16 with VoiceOver running.
     */
    func setSingleDetent(_ detent: Detent,
                         installsCollapseGuard: Bool = UISheetPresentationController.needsCollapseGuard()) {
        guard installsCollapseGuard else {
            detents = [detent]
            return
        }
        let collapseGuard = Detent.custom(identifier: Self.collapseGuardDetentIdentifier) { context in
            detent.resolvedValue(in: context) ?? context.maximumDetentValue
        }
        detents = [collapseGuard, detent]
        selectedDetentIdentifier = detent.identifier
    }
}
