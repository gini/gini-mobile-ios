//
//  View+GiniBottomSheet.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit

/**
 Accessibility affordance for the sheet's custom drag indicator.

 Supplying this to `giniBottomSheet(...)` renders the grabber as a
 tappable VoiceOver element with `label` + `hint`; double-tapping the
 grabber calls `onTap`. When the parameter is `nil` the grabber stays
 decorative (`.accessibility(hidden: true)`), preserving the original
 behaviour for callers that have not opted in.

 The caller supplies `onTap` explicitly because flipping `isPresented`
 to `false` is usually paired with caller-side cleanup (selection
 reset, view-model state teardown) the modifier cannot assume.
 */
public struct GrabberAccessibility {
    public let label: String
    public let hint: String
    public let onTap: () -> Void

    public init(label: String,
                hint: String,
                onTap: @escaping () -> Void) {
        self.label = label
        self.hint = hint
        self.onTap = onTap
    }
}

public extension View {

    /**
     Presents `content` as a bottom sheet with a custom grabber and a
     caller-supplied surface color. The detent adapts to the user's current
     `dynamicTypeSize` — `.medium` on non-accessibility sizes, `.large` on
     accessibility sizes. On iOS 16 a same-height collapse guard sits below
     the real detent (see `UISheetPresentationController.needsCollapseGuard`).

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
       - grabberAccessibility: Optional VoiceOver affordance for the
         grabber. `nil` keeps the grabber decorative; a value renders it
         as a tappable element with label, hint and `onTap` dismiss.
       - content: The sheet body.
     */
    func giniBottomSheet<Content: View>(isPresented: Binding<Bool>,
                                        backgroundColor: GiniColor,
                                        grabberColor: GiniColor,
                                        onDismiss: (() -> Void)? = nil,
                                        grabberAccessibility: GrabberAccessibility? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(GiniBottomSheetModifier(isPresented: isPresented,
                                         backgroundColor: backgroundColor,
                                         grabberColor: grabberColor,
                                         onDismiss: onDismiss,
                                         grabberAccessibility: grabberAccessibility,
                                         sheetContent: content))
    }
}

private struct GiniBottomSheetModifier<SheetContent: View>: ViewModifier {

    @Binding var isPresented: Bool
    let backgroundColor: GiniColor
    let grabberColor: GiniColor
    let onDismiss: (() -> Void)?
    let grabberAccessibility: GrabberAccessibility?
    let sheetContent: () -> SheetContent

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            VStack(spacing: 0) {
                grabber
                sheetContent()
            }
            .presentationDetents(GiniBottomSheetDetents.detents(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize))
            .presentationDragIndicator(.hidden)
            .modifier(SheetBackgroundModifier(color: backgroundColor.swiftUIColor()))
            .modifier(VoiceOverPageScrollGuardModifier())
        }
    }

    /**
     Custom replacement for the system `.presentationDragIndicator(.visible)`
     capsule so the color comes from `grabberColor`. Dimensions match
     Apple's standard drag indicator (36×5pt with a 5pt top gap) so the
     tap-target affordance reads as native.

     When `grabberAccessibility` is supplied the capsule is wrapped in a
     `Button` carrying `label` + `hint` so VoiceOver can focus it and
     double-tap dismiss (matches the PaymentReview landscape grabber).
     Otherwise it stays decorative (`.accessibility(hidden: true)`) —
     drag-to-dismiss and scrim tap still work either way.
     */
    @ViewBuilder
    private var grabber: some View {
        if let grabberAccessibility {
            grabberCapsule
                .overlay(alignment: .bottom) {
                    // Overlay sits outside layout, so the 60×44 hit frame
                    // extends UP into sheet chrome, never DOWN into
                    // sheetContent().
                    Button(action: grabberAccessibility.onTap) {
                        Color.clear
                            .frame(width: GiniBottomSheetConstants.grabberHitAreaWidth,
                                   height: GiniBottomSheetConstants.grabberHitAreaHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(grabberAccessibility.label)
                    .accessibilityHint(grabberAccessibility.hint)
                }
        } else {
            grabberCapsule
                .accessibility(hidden: true)
        }
    }

    private var grabberCapsule: some View {
        Capsule()
            .fill(grabberColor.swiftUIColor())
            .frame(width: GiniBottomSheetConstants.grabberWidth,
                   height: GiniBottomSheetConstants.grabberHeight)
            .padding(.top, GiniBottomSheetConstants.grabberTopPadding)
            .padding(.bottom, GiniBottomSheetConstants.grabberBottomPadding)
            .frame(maxWidth: .infinity)
    }
}

/**
 Consumes VoiceOver's three-finger page scroll at the sheet root on iOS 16 and leaves the content
 untouched on later releases.
 The branch depends on the OS version only, which never changes while the sheet is open, so the
 content keeps its structural identity and its `@State`.
 */
private struct VoiceOverPageScrollGuardModifier: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content
        } else {
            /// `.contain` keeps every child element and guarantees a
            /// container node that owns the scroll action on iOS 16.
            content
                .accessibilityElement(children: .contain)
                .accessibilityScrollAction(GiniBottomSheetDetents.consumeVoiceOverPageScroll)
        }
    }
}

/**
 Provides the detent sets installed by `giniBottomSheet`.
 With the collapse guard (iOS 16) the real detent is paired with a `CustomPresentationDetent` of the
 identical height, mirroring `UISheetPresentationController.setSingleDetent(_:installsCollapseGuard:)`;
 without it the set holds the real detent alone.
 */
enum GiniBottomSheetDetents {

    /**
     Fraction of the available height used by the guarded sheet at non-accessibility sizes.
     */
    static let halfFraction: CGFloat = 0.5

    /**
     Returns the real detent, paired with its collapse guard when `installsCollapseGuard` is `true`.
     With the guard, `.fraction(halfFraction)` stands in for `.medium` because SwiftUI cannot resolve
     `.medium`'s height and the guard must match the real detent exactly.
     - Parameters:
       - isAccessibilitySize: Whether the current `dynamicTypeSize` is an accessibility size.
       - installsCollapseGuard: Whether to pair the real detent with its guard. Defaults to
         `UISheetPresentationController.needsCollapseGuard`.
     - Returns: `[.large]` or `[.medium]` without the guard; `[LargeCollapseGuardDetent, .large]` or
       `[HalfCollapseGuardDetent, .fraction(halfFraction)]` with it.
     */
    static func detents(isAccessibilitySize: Bool,
                        installsCollapseGuard: Bool = UISheetPresentationController.needsCollapseGuard) -> Set<PresentationDetent> {
        guard installsCollapseGuard else {
            return [isAccessibilitySize ? .large : .medium]
        }
        return isAccessibilitySize
            ? [.custom(LargeCollapseGuardDetent.self), .large]
            : [.custom(HalfCollapseGuardDetent.self), .fraction(halfFraction)]
    }

    /**
     Consumes VoiceOver's three-finger page scroll at the sheet root so it never reaches UIKit's sheet
     collapse handling, which traps on iOS 16 for a single-detent sheet.
     Inner `ScrollView`s sit closer to the focused element and still receive the gesture first.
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
        static func height(in context: Context) -> CGFloat? {
            context.maxDetentValue
        }
    }

    /**
     Collapse guard that resolves to the same height as `.fraction(halfFraction)`.
     */
    struct HalfCollapseGuardDetent: CustomPresentationDetent {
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
    /// Hit / accessibility frame around the visible 36×5 capsule when the
    /// grabber is rendered as an interactive Button (opt-in path). Matches
    /// `PaymentReviewContentView.landscapeGrabberCapsule` — 60pt wide × 44pt
    /// tall covers Apple's 44pt minimum touch target with comfortable
    /// horizontal padding.
    static let grabberHitAreaWidth: CGFloat = 60
    static let grabberHitAreaHeight: CGFloat = 44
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
