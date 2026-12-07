//
//  View+GiniBottomSheet.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit

public extension View {

    /**
     Presents `content` as a bottom sheet with a custom grabber and a
     caller-supplied surface color. The detent adapts to the user's current
     `dynamicTypeSize` — `.medium` on non-accessibility sizes, `.large` on
     accessibility sizes. On iOS 16 with VoiceOver running a same-height
     collapse guard sits below the real detent so VoiceOver's "collapse
     sheet" action never makes UIKit index past a single-element `detents`
     array (PP-4141); everywhere else the sheet keeps its single detent,
     because iOS 27 shrinks a parent sheet with two equal-height detents
     down to its child sheet's height (PP-4158)
     (see `UISheetPresentationController.needsCollapseGuard(isVoiceOverRunning:)`).

     The caller owns `isPresented`. Programmatic dismissal is a plain
     `isPresented.wrappedValue = false`; user drag-down flips the binding
     through SwiftUI's sheet bridge.

     - Parameters:
       - isPresented: Two-way binding owned by the caller.
       - backgroundColor: Surface color for the sheet. Applied via
         `presentationBackground` on iOS 16.4+ (fully covers the sheet
         including rounded corners); on iOS 16.0 – 16.3 falls back to
         painting the sheet content's root, which covers the visible
         content area but leaves the system material on the ~2pt rounded
         corners at the top edge.
       - grabberColor: Fill color for the custom drag indicator. The
         system `.presentationDragIndicator(.visible)` is suppressed so
         the integrator can brand this colour; drag-to-dismiss itself is
         still handled by the sheet's pan recognizer.
       - onDismiss: Called when the sheet is dismissed for any reason;
         matches SwiftUI's `.sheet(isPresented:onDismiss:content:)`
         semantics.
       - content: The sheet body.
     */
    func giniBottomSheet<Content: View>(isPresented: Binding<Bool>,
                                        backgroundColor: GiniColor,
                                        grabberColor: GiniColor,
                                        onDismiss: (() -> Void)? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(GiniBottomSheetModifier(isPresented: isPresented,
                                         backgroundColor: backgroundColor,
                                         grabberColor: grabberColor,
                                         onDismiss: onDismiss,
                                         sheetContent: content))
    }
}

private struct GiniBottomSheetModifier<SheetContent: View>: ViewModifier {

    @Binding var isPresented: Bool
    let backgroundColor: GiniColor
    let grabberColor: GiniColor
    let onDismiss: (() -> Void)?
    let sheetContent: () -> SheetContent

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled

    func body(content: Content) -> some View {
        let installsCollapseGuard = UISheetPresentationController.needsCollapseGuard(isVoiceOverRunning: isVoiceOverEnabled)
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            VStack(spacing: 0) {
                grabber
                sheetContent()
            }
            .presentationDetents(GiniBottomSheetDetents.detents(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                                                                installsCollapseGuard: installsCollapseGuard))
            .presentationDragIndicator(.hidden)
            .modifier(SheetBackgroundModifier(color: backgroundColor.swiftUIColor()))
            .modifier(VoiceOverPageScrollGuardModifier())
        }
    }

    /**
     Custom replacement for the system `.presentationDragIndicator(.visible)`
     capsule so the color comes from `grabberColor`. Dimensions match
     Apple's standard drag indicator (36×5pt with a 5pt top gap) so the
     tap-target affordance reads as native. Marked accessibility-hidden —
     drag-to-dismiss is handled by the sheet itself, and VoiceOver users
     invoke dismiss via the sheet gesture, not the grabber glyph.
     */
    private var grabber: some View {
        Capsule()
            .fill(grabberColor.swiftUIColor())
            .frame(width: GiniBottomSheetConstants.grabberWidth,
                   height: GiniBottomSheetConstants.grabberHeight)
            .padding(.top, GiniBottomSheetConstants.grabberTopPadding)
            .padding(.bottom, GiniBottomSheetConstants.grabberBottomPadding)
            .frame(maxWidth: .infinity)
            .accessibility(hidden: true)
    }
}

/**
 Consumes VoiceOver's three-finger page scroll at the sheet root on iOS 16; on iOS 17 and later it
 leaves the content untouched so the accessibility tree matches the pre-PP-4141 sheet.
 The branch depends on the OS version only, never on the live VoiceOver state: a condition that
 flips while the sheet is open would give the content a new structural identity and reset its
 `@State` (validation error, scroll position). The no-op scroll handler is harmless without
 VoiceOver, and the detent set stays VoiceOver-gated because `presentationDetents` takes a value.
 */
private struct VoiceOverPageScrollGuardModifier: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content
        } else {
            // `.contain` keeps every child element and guarantees a
            // container node that owns the scroll action on iOS 16.
            content
                .accessibilityElement(children: .contain)
                .accessibilityScrollAction(GiniBottomSheetDetents.consumeVoiceOverPageScroll)
        }
    }
}

/**
 Provides the detent sets installed by `giniBottomSheet`.
 Without the collapse guard the set holds the single real detent, as before PP-4141. With the guard
 (iOS 16 with VoiceOver running) the real detent is paired with a `CustomPresentationDetent` that
 resolves to the identical height, for the same reason
 `UISheetPresentationController.setSingleDetent(_:installsCollapseGuard:)` exists: a single-detent
 sheet traps when VoiceOver collapses it on iOS 16. The guard must never be installed elsewhere,
 because iOS 27 resizes a parent sheet with two equal-height detents to its child sheet's height
 (PP-4158).
 */
enum GiniBottomSheetDetents {

    /**
     Fraction of the available height used by the guarded sheet at non-accessibility Dynamic Type sizes.
     */
    static let halfFraction: CGFloat = 0.5

    /**
     Returns the real detent, paired with its collapse guard when `installsCollapseGuard` is `true`.
     With the guard, `.fraction(halfFraction)` stands in for `.medium` because SwiftUI exposes no way
     to resolve `.medium`'s height, and the guard must match the real detent exactly.
     - Parameters:
       - isAccessibilitySize: Indicates whether the current `dynamicTypeSize` is an accessibility size.
       - installsCollapseGuard: Whether to pair the real detent with its collapse guard. Defaults to
         `UISheetPresentationController.needsCollapseGuard()`: `true` only on iOS 16 with VoiceOver
         running.
     - Returns: `[.large]` or `[.medium]` without the guard; `[LargeCollapseGuardDetent, .large]` or
       `[HalfCollapseGuardDetent, .fraction(halfFraction)]` with it.
     */
    static func detents(isAccessibilitySize: Bool,
                        installsCollapseGuard: Bool = UISheetPresentationController.needsCollapseGuard()) -> Set<PresentationDetent> {
        guard installsCollapseGuard else {
            return [isAccessibilitySize ? .large : .medium]
        }
        return isAccessibilitySize
            ? [.custom(LargeCollapseGuardDetent.self), .large]
            : [.custom(HalfCollapseGuardDetent.self), .fraction(halfFraction)]
    }

    /**
     Consumes VoiceOver's three-finger page scroll at the sheet root on iOS 16.

     The sheet has one real detent (plus a same-height collapse guard), so
     there is nothing to resize to.
     Without this handler the gesture bubbles past the content to UIKit's
     `UISheetPresentationController` accessibility layer, which on iOS 16
     resolves the "collapse sheet" request to a detent index outside the
     single-element `detents` array and traps with
     `Fatal error: Array index out of range` (Crashlytics cbc456e2).
     Inner `ScrollView`s sit closer to the focused element and still
     receive the gesture first, so content scrolling is unaffected.
     - Parameters:
       - edge: The edge VoiceOver scrolled towards. Ignored on purpose.
     */
    static func consumeVoiceOverPageScroll(_ edge: Edge) {
        /// Intentionally no-op: a single-detent sheet cannot change size.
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

/**
 Static layout constants for the sheet modifier. Lives outside
 `GiniBottomSheetModifier` because Swift forbids static stored properties
 on generic types — the modifier is parameterised by `SheetContent: View`.
 */
private enum GiniBottomSheetConstants {
    static let grabberWidth: CGFloat = 36
    static let grabberHeight: CGFloat = 5
    static let grabberTopPadding: CGFloat = 5
    static let grabberBottomPadding: CGFloat = 8
}

/**
 Applies a sheet-surface background in the right way for the runtime iOS
 version. iOS 16.4 added `presentationBackground(_:)`, which paints the
 entire sheet including its rounded top corners; on 16.0 – 16.3 the only
 available fallback is to paint the sheet content's root — which covers
 the visible content area, but leaves the system material on the ~2pt
 rounded corners at the very top edge. For the typical Gini sheet where
 the content fills the sheet surface, the fallback reads as a near-
 perfect match.
 */
private struct SheetBackgroundModifier: ViewModifier {
    let color: Color

    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationBackground(color)
        } else {
            content.background(color.ignoresSafeArea())
        }
    }
}
