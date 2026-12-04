//
//  View+GiniVoiceOverPageScroll.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI

public extension View {

    /**
     Consumes VoiceOver's three-finger page scroll at this view.
     Apply to the root of any view hosted inside a bottom sheet. Without it the scroll bubbles past
     the content to UIKit's `UISheetPresentationController` accessibility layer, which resolves
     "collapse sheet" to a detent index outside a single-element `detents` array and traps with
     "Array index out of range" (Crashlytics cbc456e2, PP-4141). Inner `ScrollView`s sit closer to
     the focused element and still receive the gesture first, so content scrolling is unaffected.
     - Returns: The view wrapped in an accessibility container that handles the scroll action.
     */
    func giniConsumingVoiceOverPageScroll() -> some View {
        self
            /// `.contain` keeps every child element and guarantees a container node that owns the scroll action on iOS 16.
            .accessibilityElement(children: .contain)
            .accessibilityScrollAction { _ in
                /// Intentionally no-op: a single-detent sheet cannot change size.
            }
    }
}
