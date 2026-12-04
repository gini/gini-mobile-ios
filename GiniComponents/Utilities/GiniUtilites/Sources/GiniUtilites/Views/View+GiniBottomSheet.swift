//
//  View+GiniBottomSheet.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI

public extension View {

    /**
     Presents `content` as a bottom sheet with a visible drag indicator. The
     detent adapts to the user's current `dynamicTypeSize` — half height on
     non-accessibility sizes, `.large` on accessibility sizes. A same-height
     collapse guard sits below the real detent so VoiceOver's "collapse sheet"
     action never makes UIKit index past a single-element `detents` array
     (see `UISheetPresentationController.setSingleDetent(_:)`).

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
                .presentationDetents(GiniBottomSheetDetents.detents(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize))
                .presentationDragIndicator(.visible)
                // `.contain` keeps every child element and guarantees a
                // container node that owns the scroll action on iOS 16.
                .accessibilityElement(children: .contain)
                .accessibilityScrollAction(consumeVoiceOverPageScroll)
        }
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

/**
 Provides the detent sets installed by `giniBottomSheet`.
 Each set pairs the real detent with a `CustomPresentationDetent` that resolves to the identical
 height, for the same reason `UISheetPresentationController.setSingleDetent(_:)` exists: a
 single-detent sheet traps when VoiceOver collapses it.
 */
enum GiniBottomSheetDetents {

    /**
     Fraction of the available height used by the sheet at non-accessibility Dynamic Type sizes.
     */
    static let halfFraction: CGFloat = 0.5

    /**
     Returns the real detent paired with its collapse guard.
     `.fraction(halfFraction)` stands in for `.medium` because SwiftUI exposes no way to resolve
     `.medium`'s height, and the guard must match the real detent exactly.
     - Parameters:
       - isAccessibilitySize: Indicates whether the current `dynamicTypeSize` is an accessibility size.
     - Returns: `[LargeCollapseGuardDetent, .large]` for accessibility sizes, otherwise
       `[HalfCollapseGuardDetent, .fraction(halfFraction)]`.
     */
    static func detents(isAccessibilitySize: Bool) -> Set<PresentationDetent> {
        isAccessibilitySize
            ? [.custom(LargeCollapseGuardDetent.self), .large]
            : [.custom(HalfCollapseGuardDetent.self), .fraction(halfFraction)]
    }

    /**
     Collapse guard that resolves to the same height as `.large`.
     */
    struct LargeCollapseGuardDetent: CustomPresentationDetent {
        /**
         Returns the height of the `.large` detent.
         - Parameters:
           - context: The resolution context supplied by SwiftUI.
         - Returns: `context.maxDetentValue`.
         */
        static func height(in context: Context) -> CGFloat? {
            context.maxDetentValue
        }
    }

    /**
     Collapse guard that resolves to the same height as `.fraction(halfFraction)`.
     */
    struct HalfCollapseGuardDetent: CustomPresentationDetent {
        /**
         Returns the height of the `.fraction(halfFraction)` detent.
         - Parameters:
           - context: The resolution context supplied by SwiftUI.
         - Returns: `context.maxDetentValue` multiplied by `halfFraction`.
         */
        static func height(in context: Context) -> CGFloat? {
            context.maxDetentValue * halfFraction
        }
    }
}
