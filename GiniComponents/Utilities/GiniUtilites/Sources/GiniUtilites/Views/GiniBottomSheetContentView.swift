//
//  GiniBottomSheetContentView.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

/**
 Root view for bottom sheet view controllers that consumes VoiceOver's three-finger page scroll.
 VoiceOver walks the accessibility chain from the focused element upwards until something handles
 the scroll. When nothing does, the request reaches UIKit's private sheet accessibility layer, which
 resolves "collapse sheet" to a detent index outside a single-element `detents` array and traps with
 "Array index out of range" (Crashlytics cbc456e2, PP-4141). Consuming the scroll here stops the walk
 at the sheet content. Scroll views inside the sheet sit closer to the focused element, so they still
 scroll first; this view is reached only when they cannot scroll further.
 */
public final class GiniBottomSheetContentView: UIView {

    /**
     Consumes the page scroll so UIKit's sheet accessibility layer never receives it.
     - Parameters:
       - direction: The scroll direction requested by VoiceOver. Every direction is consumed.
     - Returns: `true`, so VoiceOver treats the scroll as handled.
     */
    public override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        true
    }
}
