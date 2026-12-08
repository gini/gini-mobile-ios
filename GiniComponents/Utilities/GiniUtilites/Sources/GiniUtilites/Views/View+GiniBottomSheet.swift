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
     accessibility sizes.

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

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            VStack(spacing: 0) {
                grabber
                sheetContent()
            }
            .presentationDetents([detent])
            .presentationDragIndicator(.hidden)
            .modifier(SheetBackgroundModifier(color: backgroundColor.swiftUIColor()))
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

    private var detent: PresentationDetent {
        dynamicTypeSize.isAccessibilitySize ? .large : .medium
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
