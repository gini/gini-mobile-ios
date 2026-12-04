//
//  View+GiniBottomSheet.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI

public extension View {

    /**
     Presents `content` as a bottom sheet with a visible drag indicator. The
     detent adapts to the user's current `dynamicTypeSize` — `.medium` on
     non-accessibility sizes, `.large` on accessibility sizes.

     The caller owns `isPresented`. Programmatic dismissal is a plain
     `isPresented.wrappedValue = false`; user drag-down flips the binding
     through SwiftUI's sheet bridge.

     - Parameters:
       - isPresented: Two-way binding owned by the caller.
       - onDismiss: Called when the sheet is dismissed for any reason;
         matches SwiftUI's `.sheet(isPresented:onDismiss:content:)`
         semantics.
       - content: The sheet body.
     */
    func giniBottomSheet<Content: View>(isPresented: Binding<Bool>,
                                        onDismiss: (() -> Void)? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(GiniBottomSheetModifier(isPresented: isPresented,
                                         onDismiss: onDismiss,
                                         sheetContent: content))
    }
}

private struct GiniBottomSheetModifier<SheetContent: View>: ViewModifier {

    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    let sheetContent: () -> SheetContent

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            sheetContent()
                .presentationDetents([detent])
                .presentationDragIndicator(.visible)
                // `.contain` keeps every child element and guarantees a
                // container node that owns the scroll action on iOS 16.
                .accessibilityElement(children: .contain)
                .accessibilityScrollAction(consumeVoiceOverPageScroll)
        }
    }

    private var detent: PresentationDetent {
        dynamicTypeSize.isAccessibilitySize ? .large : .medium
    }

    /**
     Consumes VoiceOver's three-finger page scroll at the sheet root.

     The sheet has exactly one detent, so there is nothing to resize to.
     Without this handler the gesture bubbles past the content to UIKit's
     `UISheetPresentationController` accessibility layer, which on iOS 16
     resolves the "collapse sheet" request to a detent index outside the
     single-element `detents` array and traps with
     `Fatal error: Array index out of range` (Crashlytics cbc456e2).
     Inner `ScrollView`s sit closer to the focused element and still
     receive the gesture first, so content scrolling is unaffected.
     */
    private func consumeVoiceOverPageScroll(_: Edge) {
        /// Intentionally no-op: a single-detent sheet cannot change size.
    }
}
