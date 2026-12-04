//
//  UISheetPresentationController+CollapseGuard.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

extension UISheetPresentationController {

    /**
     Identifier of the collapse-guard detent that `setSingleDetent(_:)` installs below the real detent.
     */
    static let collapseGuardDetentIdentifier = Detent.Identifier("giniCollapseGuard")

    /**
     Installs `detent` as the sheet's only reachable height while keeping `detents` at two elements.
     VoiceOver's "collapse sheet" action (three-finger swipe up) reaches UIKit's private
     `-[UISheetPresentationControllerAccessibility _accessibilityCollapseSheet]`, which reads
     `detents[currentIndex - 1]` without a bounds check. A single-element array therefore traps with
     "Array index out of range". A guard detent that resolves to the same height as `detent` is placed
     first, so collapsing lands on it and the sheet does not move. `selectedDetentIdentifier` is set to
     `detent` so the sheet opens on the real detent.
     - Parameters:
       - detent: The detent the sheet should rest on. Its resolved height drives the guard; when it is
         inactive in the resolution context the guard falls back to `maximumDetentValue`.
     */
    func setSingleDetent(_ detent: Detent) {
        let collapseGuard = Detent.custom(identifier: Self.collapseGuardDetentIdentifier) { context in
            detent.resolvedValue(in: context) ?? context.maximumDetentValue
        }
        detents = [collapseGuard, detent]
        selectedDetentIdentifier = detent.identifier
    }
}
