//
//  UISheetPresentationController+CollapseGuard.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

extension UISheetPresentationController {

    /**
     Identifier of the collapse-guard detent that `setSingleDetent(_:installsCollapseGuard:)` installs on iOS 16.
     */
    static let collapseGuardDetentIdentifier = Detent.Identifier("giniCollapseGuard")

    /**
     Whether a single-detent sheet needs the collapse guard: `true` on iOS 16 only.
     On iOS 16 VoiceOver's "collapse sheet" action indexes past a single-element `detents` array; on
     later releases a sheet with two equal-height detents is shrunk to its child sheet's height, so
     the guard must not be installed there. The gate ignores the live VoiceOver state on purpose, so a
     sheet stays guarded when VoiceOver is switched on after presentation.
     */
    static var needsCollapseGuard: Bool {
        if #available(iOS 17, *) {
            return false
        }
        return true
    }

    /**
     Installs `detent` as the sheet's only reachable height.
     With the guard, a custom detent resolving to the same height is placed in front of `detent` and
     `detent` is selected, so VoiceOver's collapse action lands on the guard and the sheet does not
     move. Without it, `detents` holds just `detent` and `selectedDetentIdentifier` is left untouched.
     - Parameters:
       - detent: The detent the sheet rests on. Drives the guard's height; an inactive detent falls
         back to `maximumDetentValue`.
       - installsCollapseGuard: Whether to pair `detent` with the guard. Defaults to `needsCollapseGuard`.
     */
    func setSingleDetent(_ detent: Detent,
                         installsCollapseGuard: Bool = UISheetPresentationController.needsCollapseGuard) {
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
