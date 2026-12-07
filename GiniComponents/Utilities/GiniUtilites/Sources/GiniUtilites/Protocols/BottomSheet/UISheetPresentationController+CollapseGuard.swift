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
     Whether single-detent sheets need the VoiceOver collapse guard on the running OS.

     The guard exists for the iOS 16 crash in PP-4141 (`detents[currentIndex - 1]` read without a
     bounds check when VoiceOver collapses a single-detent sheet). On iOS 27 the guard itself is
     harmful: once a sheet whose `detents` hold two equal heights presents a child sheet, UIKit resizes
     the parent to the child's height, so the parent disappears behind it (PP-4158, fraud warning
     hidden behind the IBAN selection sheet). The crash was only reproduced on iOS 16, so the guard is
     limited to that release and every later OS gets a plain single-detent sheet.
     */
    static var needsCollapseGuard: Bool {
        if #available(iOS 17, *) {
            return false
        }
        return true
    }

    /**
     Installs `detent` as the sheet's only reachable height.

     With `installsCollapseGuard` the `detents` array keeps two elements: VoiceOver's "collapse sheet"
     action (three-finger swipe up) reaches UIKit's private
     `-[UISheetPresentationControllerAccessibility _accessibilityCollapseSheet]`, which reads
     `detents[currentIndex - 1]` without a bounds check, so a single-element array traps with
     "Array index out of range" on iOS 16. A guard detent that resolves to the same height as `detent`
     is placed first, so collapsing lands on it and the sheet does not move. Without the guard the
     sheet gets `[detent]` only — the iOS 27 stacked-sheet layout treats two equal-height detents as a
     request to shrink the parent to its child's height (PP-4158). `selectedDetentIdentifier` is set to
     `detent` in both cases so the sheet opens on the real detent.
     - Parameters:
       - detent: The detent the sheet should rest on. Its resolved height drives the guard; when it is
         inactive in the resolution context the guard falls back to `maximumDetentValue`.
       - installsCollapseGuard: Whether to pair `detent` with the collapse guard. Defaults to
         `needsCollapseGuard`, which is `true` on iOS 16 only.
     */
    func setSingleDetent(_ detent: Detent,
                         installsCollapseGuard: Bool = UISheetPresentationController.needsCollapseGuard) {
        if installsCollapseGuard {
            let collapseGuard = Detent.custom(identifier: Self.collapseGuardDetentIdentifier) { context in
                detent.resolvedValue(in: context) ?? context.maximumDetentValue
            }
            detents = [collapseGuard, detent]
        } else {
            detents = [detent]
        }
        selectedDetentIdentifier = detent.identifier
    }
}
