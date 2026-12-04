//
//  UISheetPresentationController+CollapseGuard.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

extension UISheetPresentationController {

    /** Identifier of the collapse-guard detent that `setSingleDetent(_:)` installs below the real one. */
    static let collapseGuardDetentIdentifier = Detent.Identifier("giniCollapseGuard")

    /**
     Installs `detent` as the sheet's only reachable height without leaving the
     sheet with a single-element `detents` array.

     VoiceOver's "collapse sheet" action (three-finger swipe up on the sheet,
     `accessibilityScrollUpPage`) routes through UIKit's private
     `-[UISheetPresentationControllerAccessibility _accessibilityCollapseSheet]`,
     which subscripts `detents[currentIndex - 1]` without a bounds check. With
     exactly one detent that index is `-1` and the process traps with
     "Array index out of range". A guard detent that resolves to the same
     height as `detent` is prepended, so collapsing lands on it and the sheet
     does not move. `selectedDetentIdentifier` is pointed at `detent` so the
     sheet opens on the real detent.
     */
    func setSingleDetent(_ detent: Detent) {
        let collapseGuard = Detent.custom(identifier: Self.collapseGuardDetentIdentifier) { context in
            detent.resolvedValue(in: context) ?? context.maximumDetentValue
        }
        detents = [collapseGuard, detent]
        selectedDetentIdentifier = detent.identifier
    }
}
