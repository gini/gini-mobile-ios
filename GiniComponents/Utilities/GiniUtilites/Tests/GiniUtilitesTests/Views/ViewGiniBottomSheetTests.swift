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

/// Returns false on iOS 26+ because the SwiftUI presentation hosting
/// controller populates its accessibility tree lazily, and a headless
/// CI simulator without VoiceOver never completes that materialization;
/// the walker returns nil for both the opt-in and the opt-out cases.
/// True everywhere else — iOS 15–18 simulator, physical device, etc.
///
/// Non-isolated so it can be referenced from Swift Testing's Sendable
/// `.enabled(if:)` autoclosure parameter from a `@MainActor` suite.
private func swiftUIAccessibilityBridgeTestable() -> Bool {
    if #available(iOS 26, *) {
        return false
    }
    return true
}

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

    @Test("Modifier accepts an optional grabberAccessibility payload")
    func modifierAcceptsGrabberAccessibility() {
        let isPresented = Binding<Bool>.constant(false)
        let a11y = GrabberAccessibility(label: "Drag handle",
                                        hint: "Double tap to close",
                                        onTap: { })
        _ = EmptyView().giniBottomSheet(isPresented: isPresented,
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor,
                                        grabberAccessibility: a11y) {
            Text("sheet content")
        }
    }

    @Test("Modifier defaults grabberAccessibility to nil when omitted")
    func modifierDefaultsGrabberAccessibilityToNil() {
        let isPresented = Binding<Bool>.constant(false)
        _ = EmptyView().giniBottomSheet(isPresented: isPresented,
                                        backgroundColor: testBackgroundColor,
                                        grabberColor: testGrabberColor,
                                        onDismiss: { }) {
            Color.clear
        }
    }
}

/**
 Pins the shape of the `GrabberAccessibility` payload that opts a sheet's
 grabber into VoiceOver: label and hint are read back, and the stored
 `onTap` closure fires on invocation (PP-4162).
 */
@Suite("View+GiniBottomSheet — GrabberAccessibility")
struct GrabberAccessibilityTests {

    @Test("Init stores label and hint")
    func initStoresLabelAndHint() {
        let a11y = GrabberAccessibility(label: "Drag handle",
                                        hint: "Double tap to close",
                                        onTap: { })

        #expect(a11y.label == "Drag handle")
        #expect(a11y.hint == "Double tap to close")
    }

    @Test("onTap fires the supplied closure")
    func onTapFiresClosure() {
        var tapCount = 0
        let a11y = GrabberAccessibility(label: "L",
                                        hint: "H",
                                        onTap: { tapCount += 1 })

        a11y.onTap()
        a11y.onTap()

        #expect(tapCount == 2)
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
/**
 Presents a real sheet in a window and walks its view hierarchy for
 VoiceOver elements. Proves the custom grabber is exposed to VoiceOver
 as a tappable element with the supplied label + hint when the caller
 passes `grabberAccessibility`, and stays accessibility-hidden when it
 does not.
 */
@Suite("View+GiniBottomSheet — grabber accessibility exposure")
@MainActor
struct ViewGiniBottomSheetGrabberAccessibilityTests {

    private enum Constants {
        static let presentationTimeout: TimeInterval = 2
        static let runLoopStep: TimeInterval = 0.05
        /// Fixed cycles pumped after sheet presentation so SwiftUI
        /// finishes building the a11y tree. 40 × 0.05 s ≈ 2 s — enough
        /// for iOS 26's async presentation hosting controller to settle.
        static let layoutSettleCycles = 40
        static let grabberLabel = "Sheet handle"
        static let grabberHint = "Double tap to close"
    }

    @Test("Grabber is exposed as a VoiceOver button that activates onTap when grabberAccessibility is supplied",
          .enabled(if: swiftUIAccessibilityBridgeTestable(),
                   "iOS 26 simulator in headless CI does not populate SwiftUI's accessibility tree without VoiceOver running. Verified on iOS 18 simulator and physical device."))
    func grabberExposedWhenOptedIn() throws {
        var tapCount = 0
        let a11y = GrabberAccessibility(label: Constants.grabberLabel,
                                        hint: Constants.grabberHint,
                                        onTap: { tapCount += 1 })
        let presented = try presentSheet(grabberAccessibility: a11y)
        defer { presented.tearDown() }

        let element = try #require(waitForGrabberElement(in: presented.controller.view),
                                   "One exposed accessibility element must carry the grabber label — a hidden descendant holding the string does not count")

        #expect(element.accessibilityLabel == Constants.grabberLabel)
        #expect(element.accessibilityHint == Constants.grabberHint,
                "The same element must carry both label and hint so VoiceOver reads them together")
        #expect(element.accessibilityTraits.contains(.button),
                "The element must carry the .button trait so VoiceOver announces the activation affordance")

        let activated = element.accessibilityActivate()
        #expect(activated,
                "accessibilityActivate must succeed on a Button-backed element")
        #expect(tapCount == 1,
                "Activating the grabber element must invoke the supplied onTap closure exactly once")
    }

    @Test("Grabber is absent from the accessibility tree when grabberAccessibility is not supplied",
          .enabled(if: swiftUIAccessibilityBridgeTestable(),
                   "iOS 26 simulator in headless CI does not populate SwiftUI's accessibility tree without VoiceOver running. Verified on iOS 18 simulator and physical device."))
    func grabberHiddenByDefault() throws {
        let presented = try presentSheet(grabberAccessibility: nil)
        defer { presented.tearDown() }

        #expect(findGrabberElement(in: presented.controller.view) == nil,
                "Control case: no caller opted in, so no accessibility element should carry the grabber label")
    }


    private struct PresentedSheet {
        let window: UIWindow
        let host: UIHostingController<AnyView>
        let controller: UIViewController

        func tearDown() {
            host.dismiss(animated: false)
            window.isHidden = true
        }
    }

    private func presentSheet(grabberAccessibility: GrabberAccessibility?) throws -> PresentedSheet {
        let root = Color.clear
            .giniBottomSheet(isPresented: .constant(true),
                             backgroundColor: testBackgroundColor,
                             grabberColor: testGrabberColor,
                             grabberAccessibility: grabberAccessibility) {
                Text("sheet content")
            }
        let host = UIHostingController(rootView: AnyView(root))
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()

        let presentDeadline = Date().addingTimeInterval(Constants.presentationTimeout)
        while host.presentedViewController == nil && Date() < presentDeadline {
            RunLoop.main.run(until: Date().addingTimeInterval(Constants.runLoopStep))
        }
        let controller = try #require(host.presentedViewController)

        /// iOS 26's SwiftUI presentation hosting controller leaves its
        /// inner HostingView at zero bounds until the system finishes
        /// the presentation animation, which the test environment never
        /// progresses. Force the presented view to the window's size
        /// and pump a settle period so SwiftUI finishes building the
        /// accessibility tree before the walker runs.
        if controller.view.bounds.isEmpty {
            controller.view.frame = window.bounds
        }
        for _ in 0..<Constants.layoutSettleCycles {
            RunLoop.main.run(until: Date().addingTimeInterval(Constants.runLoopStep))
            window.layoutIfNeeded()
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
        }

        return PresentedSheet(window: window, host: host, controller: controller)
    }

    /**
     Polls `findGrabberElement(in:)` on every run-loop step until it
     returns a non-nil element or the timeout elapses. Covers iOS 26's
     SwiftUI accessibility tree populating a few cycles after layout.
     */
    private func waitForGrabberElement(in root: UIView) -> NSObject? {
        let deadline = Date().addingTimeInterval(Constants.presentationTimeout)
        while Date() < deadline {
            if let found = findGrabberElement(in: root) {
                return found
            }
            RunLoop.main.run(until: Date().addingTimeInterval(Constants.runLoopStep))
        }
        return findGrabberElement(in: root)
    }

    /**
     Returns the single exposed accessibility element whose
     `accessibilityLabel` matches `Constants.grabberLabel`, or `nil` when
     no such element exists. Non-accessibility nodes and hidden
     descendants are filtered out so a string surviving on a background
     view cannot satisfy an assertion that expects a VoiceOver-focusable
     control.
     */
    private func findGrabberElement(in root: UIView) -> NSObject? {
        var match: NSObject?
        walkAccessibility(root) { element in
            guard match == nil else { return }
            guard element.isAccessibilityElement else { return }
            guard element.accessibilityLabel == Constants.grabberLabel else { return }
            match = element
        }
        return match
    }

    /**
     Depth-first visit of every accessibility node reachable from
     `root`: `UIView` descendants, synthetic SwiftUI accessibility
     children surfaced via `accessibilityElements`, and nested
     `UIAccessibilityElement` instances. Deduplicates by object identity
     so a container that both lists its subviews and exposes them as
     `accessibilityElements` is not visited twice.

     - Parameters:
       - root: The object whose accessibility subtree to traverse.
       - visit: Invoked once per unique node, in DFS order.
     */
    private func walkAccessibility(_ root: AnyObject,
                                   visit: (NSObject) -> Void) {
        var stack: [AnyObject] = [root]
        var seen: Set<ObjectIdentifier> = []
        while let current = stack.popLast() {
            let id = ObjectIdentifier(current)
            if seen.contains(id) { continue }
            seen.insert(id)

            if let element = current as? NSObject {
                visit(element)
            }
            if let container = current as? NSObject,
               let elements = container.value(forKey: "accessibilityElements") as? [AnyObject] {
                stack.append(contentsOf: elements)
            }
            if let view = current as? UIView {
                stack.append(contentsOf: view.subviews as [AnyObject])
            }
        }
    }
}
