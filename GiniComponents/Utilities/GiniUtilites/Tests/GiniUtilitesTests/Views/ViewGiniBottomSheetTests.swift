//
//  ViewGiniBottomSheetTests.swift
//  GiniUtilitesTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import Testing
import UIKit
@testable import GiniUtilites

private let testBackgroundColor = GiniColor(lightModeColor: .clear, darkModeColor: .clear)
private let testGrabberColor = GiniColor(lightModeColor: .clear, darkModeColor: .clear)

/**
 Compile-time smoke tests for the public API shape. Runtime sheet
 presentation is Apple's and is verified via previews + manual QA.
 */
@Suite("View+GiniBottomSheet — public API shape")
struct ViewGiniBottomSheetTests {

    @Test("Modifier is available on View with isPresented and content")
    func modifierTakesIsPresentedAndContent() {
        let isPresented = Binding<Bool>.constant(false)
        _ = EmptyView().giniBottomSheet(isPresented: isPresented,
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor) {
            Text("sheet content")
        }
    }

    @Test("Modifier accepts an optional onDismiss callback")
    func modifierAcceptsOnDismiss() {
        let isPresented = Binding<Bool>.constant(false)
        _ = EmptyView().giniBottomSheet(isPresented: isPresented,
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor,
                                        onDismiss: { }) {
            Text("sheet content")
        }
    }

    @Test("Modifier defaults onDismiss to nil when omitted")
    func modifierDefaultsOnDismissToNil() {
        let isPresented = Binding<Bool>.constant(false)
        _ = EmptyView().giniBottomSheet(isPresented: isPresented,
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor) {
            Color.clear
        }
    }
}

/**
 Pins the detent sets `giniBottomSheet` installs. Without the collapse guard
 (iOS 17+, or VoiceOver off) the set holds the single pre-PP-4141 detent, so
 a parent sheet is never shrunk to its child's height (PP-4158). With the
 guard (iOS 16 + VoiceOver) the real detent is paired with a same-height
 guard so UIKit never sees a single-element `detents` array (PP-4141).
 */
@Suite("View+GiniBottomSheet — detent sets")
struct GiniBottomSheetDetentsTests {

    @Test("Without the guard, non-accessibility sizes install .medium alone")
    func nonAccessibilitySetWithoutGuardIsMedium() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: false,
                                                     installsCollapseGuard: false)

        #expect(detents == [.medium])
    }

    @Test("Without the guard, accessibility sizes install .large alone")
    func accessibilitySetWithoutGuardIsLarge() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: true,
                                                     installsCollapseGuard: false)

        #expect(detents == [.large])
    }

    @Test("With the guard, non-accessibility sizes pair the half-height detent with its collapse guard")
    func nonAccessibilitySetWithGuardPairsHalfWithGuard() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: false,
                                                     installsCollapseGuard: true)

        #expect(detents.count == 2)
        #expect(detents.contains(.fraction(GiniBottomSheetDetents.halfFraction)))
        #expect(detents.contains(.custom(GiniBottomSheetDetents.HalfCollapseGuardDetent.self)))
    }

    @Test("With the guard, accessibility sizes pair .large with its collapse guard")
    func accessibilitySetWithGuardPairsLargeWithGuard() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: true,
                                                     installsCollapseGuard: true)

        #expect(detents.count == 2)
        #expect(detents.contains(.large))
        #expect(detents.contains(.custom(GiniBottomSheetDetents.LargeCollapseGuardDetent.self)))
    }

    @Test("Default guard flag follows needsCollapseGuard, so the simulator gets the single detent",
          arguments: [true, false])
    func defaultFollowsNeedsCollapseGuard(isAccessibilitySize: Bool) {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: isAccessibilitySize)
        let expected = GiniBottomSheetDetents.detents(isAccessibilitySize: isAccessibilitySize,
                                                      installsCollapseGuard: UISheetPresentationController.needsCollapseGuard())

        #expect(detents == expected)
    }

    @Test("Half fraction is one half so the guard can mirror it exactly")
    func halfFractionIsOneHalf() {
        #expect(GiniBottomSheetDetents.halfFraction == 0.5)
    }

    @Test("VoiceOver page scroll is consumed without resizing for every edge",
          arguments: Edge.allCases)
    func voiceOverPageScrollIsConsumed(edge: Edge) {
        GiniBottomSheetDetents.consumeVoiceOverPageScroll(edge)
    }
}

/**
 Presents a real sheet in a window so SwiftUI bridges the detent set to
 `UISheetPresentationController`, then inspects the bridged detents. The
 modifier reads the live VoiceOver state from the environment, which cannot
 be overridden, so these tests pin the layout the current runtime produces:
 the single real detent on the simulator (VoiceOver off), and on iOS 16 with
 VoiceOver running the collapse guard resolving to exactly the real height.
 */
@Suite("View+GiniBottomSheet — presented detents")
@MainActor
struct ViewGiniBottomSheetPresentedDetentsTests {

    private enum Constants {
        static let maximumDetentValue: CGFloat = 800
        static let presentationTimeout: TimeInterval = 2
        static let runLoopStep: TimeInterval = 0.05
    }

    @Test("Non-accessibility size: single .medium detent without VoiceOver, guarded half height with it")
    func halfDetentLayout() throws {
        let presented = try presentSheet(dynamicTypeSize: .large)
        defer { presented.tearDown() }
        let detents = try #require(presented.controller.sheetPresentationController?.detents)

        guard UISheetPresentationController.needsCollapseGuard() else {
            #expect(detents.count == 1)
            #expect(detents.first?.identifier == .medium)
            return
        }
        let context = FixedDetentResolutionContext(maximumDetentValue: Constants.maximumDetentValue)
        #expect(detents.count == 2)
        let collapseGuard = try #require(detents.first?.resolvedValue(in: context))
        let real = try #require(detents.last?.resolvedValue(in: context))
        #expect(collapseGuard == real)
        #expect(collapseGuard == Constants.maximumDetentValue * GiniBottomSheetDetents.halfFraction)
    }

    @Test("Accessibility size: single .large detent without VoiceOver, guarded full height with it")
    func largeDetentLayout() throws {
        let presented = try presentSheet(dynamicTypeSize: .accessibility3)
        defer { presented.tearDown() }
        let detents = try #require(presented.controller.sheetPresentationController?.detents)

        guard UISheetPresentationController.needsCollapseGuard() else {
            #expect(detents.count == 1)
            #expect(detents.first?.identifier == .large)
            return
        }
        let context = FixedDetentResolutionContext(maximumDetentValue: Constants.maximumDetentValue)
        #expect(detents.count == 2)
        let collapseGuard = try #require(detents.first?.resolvedValue(in: context))
        let real = try #require(detents.last?.resolvedValue(in: context))
        #expect(collapseGuard == real)
        #expect(collapseGuard == Constants.maximumDetentValue)
    }

    /// Keeps the window and host alive for the duration of a test and dismisses on tear-down.
    private struct PresentedSheet {
        let window: UIWindow
        let host: UIHostingController<AnyView>
        let controller: UIViewController

        func tearDown() {
            host.dismiss(animated: false)
            window.isHidden = true
        }
    }

    /// Hosts `.giniBottomSheet(isPresented: true)` in a key window and pumps the
    /// main run loop until UIKit has presented the sheet.
    private func presentSheet(dynamicTypeSize: DynamicTypeSize) throws -> PresentedSheet {
        let root = Color.clear
            .giniBottomSheet(isPresented: .constant(true),
                             backgroundColor: testBackgroundColor,
                             grabberColor: testGrabberColor) {
                Text("sheet content")
            }
            .environment(\.dynamicTypeSize, dynamicTypeSize)
        let host = UIHostingController(rootView: AnyView(root))
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()

        let deadline = Date().addingTimeInterval(Constants.presentationTimeout)
        while host.presentedViewController == nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(Constants.runLoopStep))
        }
        let controller = try #require(host.presentedViewController)
        return PresentedSheet(window: window, host: host, controller: controller)
    }
}

/**
 Renders a host view with `.giniBottomSheet` applied in a window so
 SwiftUI evaluates the modifier's body and the `detent` computed
 property. Exercises both the non-accessibility and the accessibility
 `dynamicTypeSize` branches.
 */
@Suite("View+GiniBottomSheet — rendering branches")
@MainActor
struct ViewGiniBottomSheetRenderingTests {

    @Test("Host renders with isPresented false (detent set but sheet not shown)")
    func rendersIsPresentedFalse() {
        renderAndLayout(
            Color.clear.giniBottomSheet(isPresented: .constant(false),
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor) {
                Text("sheet")
            }
        )
    }

    @Test("Host renders at an accessibility Dynamic Type size (.large detent branch)")
    func rendersAtAccessibilitySize() {
        renderAndLayout(
            Color.clear
                .giniBottomSheet(isPresented: .constant(false),
                                 backgroundColor: testBackgroundColor,
                                 grabberColor: testGrabberColor) {
                    Text("sheet")
                }
                .environment(\.dynamicTypeSize, .accessibility3)
        )
    }

    @Test("Host renders with isPresented true so SwiftUI executes the sheet content closure")
    func rendersIsPresentedTrue() {
        renderAndLayout(
            Color.clear.giniBottomSheet(isPresented: .constant(true),
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor,
                                        onDismiss: { }) {
                Text("sheet content")
            }
        )
    }

    @Test("Host renders with isPresented true at an accessibility size so both branches execute")
    func rendersIsPresentedTrueAtAccessibilitySize() {
        renderAndLayout(
            Color.clear
                .giniBottomSheet(isPresented: .constant(true),
                                 backgroundColor: testBackgroundColor,
                                 grabberColor: testGrabberColor) {
                    Text("sheet content")
                }
                .environment(\.dynamicTypeSize, .accessibility3)
        )
    }

    private func renderAndLayout(_ view: some View) {
        let hosting = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
        window.rootViewController = hosting
        window.isHidden = false
        hosting.view.setNeedsLayout()
        hosting.view.layoutIfNeeded()
    }
}
