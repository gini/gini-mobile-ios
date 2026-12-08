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
 Pins the detent sets `giniBottomSheet` installs: the real detent alone
 without the collapse guard (iOS 17+), paired with a same-height guard
 with it (iOS 16).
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

}

/**
 Presents a real sheet in a window so SwiftUI bridges the detent set to
 `UISheetPresentationController`. Pins the runtime layout: the single real
 detent on iOS 17+, the collapse guard at the real height on iOS 16.
 */
@Suite("View+GiniBottomSheet — presented detents")
@MainActor
struct ViewGiniBottomSheetPresentedDetentsTests {

    private enum Constants {
        static let maximumDetentValue: CGFloat = 800
        static let presentationTimeout: TimeInterval = 2
        static let runLoopStep: TimeInterval = 0.05
    }

    @Test("Bridged detents match the size class: .medium or .large alone on iOS 17+, guarded on iOS 16",
          arguments: [(DynamicTypeSize.large, UISheetPresentationController.Detent.Identifier.medium, 0.5),
                      (DynamicTypeSize.accessibility3, UISheetPresentationController.Detent.Identifier.large, 1.0)])
    func bridgedDetentsMatchSizeClass(dynamicTypeSize: DynamicTypeSize,
                                     realIdentifier: UISheetPresentationController.Detent.Identifier,
                                     heightFraction: CGFloat) throws {
        let presented = try presentSheet(dynamicTypeSize: dynamicTypeSize)
        defer { presented.tearDown() }
        let detents = try #require(presented.controller.sheetPresentationController?.detents)

        guard UISheetPresentationController.needsCollapseGuard else {
            #expect(detents.count == 1)
            #expect(detents.first?.identifier == realIdentifier)
            return
        }
        let context = FixedDetentResolutionContext(maximumDetentValue: Constants.maximumDetentValue)
        #expect(detents.count == 2)
        let collapseGuard = try #require(detents.first?.resolvedValue(in: context))
        #expect(collapseGuard == detents.last?.resolvedValue(in: context))
        #expect(collapseGuard == Constants.maximumDetentValue * heightFraction)
    }

    /**
     Keeps the window and host alive for the duration of a test and dismisses on tear-down.
     */
    private struct PresentedSheet {
        let window: UIWindow
        let host: UIHostingController<AnyView>
        let controller: UIViewController

        func tearDown() {
            host.dismiss(animated: false)
            window.isHidden = true
        }
    }

    /**
     Hosts `.giniBottomSheet(isPresented: true)` in a key window and pumps the
     main run loop until UIKit has presented the sheet.
     */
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
