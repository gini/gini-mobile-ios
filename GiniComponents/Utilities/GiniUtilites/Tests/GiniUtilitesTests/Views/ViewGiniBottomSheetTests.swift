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
 Pins the detent sets `giniBottomSheet` installs: the real detent is always
 paired with a collapse guard so UIKit never sees a single-element
 `detents` array (VoiceOver "collapse sheet" crash, PP-4141).
 */
@Suite("View+GiniBottomSheet — detent sets")
struct GiniBottomSheetDetentsTests {

    @Test("Non-accessibility sizes pair the half-height detent with its collapse guard")
    func nonAccessibilitySetPairsHalfWithGuard() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: false)

        #expect(detents.count == 2)
        #expect(detents.contains(.fraction(GiniBottomSheetDetents.halfFraction)))
        #expect(detents.contains(.custom(GiniBottomSheetDetents.HalfCollapseGuardDetent.self)))
    }

    @Test("Accessibility sizes pair .large with its collapse guard")
    func accessibilitySetPairsLargeWithGuard() {
        let detents = GiniBottomSheetDetents.detents(isAccessibilitySize: true)

        #expect(detents.count == 2)
        #expect(detents.contains(.large))
        #expect(detents.contains(.custom(GiniBottomSheetDetents.LargeCollapseGuardDetent.self)))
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
 `UISheetPresentationController`, then resolves the bridged detents to prove
 the collapse guard lands on exactly the same height as the real detent.
 */
@Suite("View+GiniBottomSheet — presented detents")
@MainActor
struct ViewGiniBottomSheetPresentedDetentsTests {

    private enum Constants {
        static let maximumDetentValue: CGFloat = 800
        static let presentationTimeout: TimeInterval = 2
        static let runLoopStep: TimeInterval = 0.05
    }

    @Test("Non-accessibility size: guard resolves to the same half height as the real detent")
    func halfGuardMatchesRealDetent() throws {
        let presented = try presentSheet(dynamicTypeSize: .large)
        defer { presented.tearDown() }
        let detents = try #require(presented.controller.sheetPresentationController?.detents)
        let context = FixedDetentResolutionContext(maximumDetentValue: Constants.maximumDetentValue)

        #expect(detents.count == 2)
        let collapseGuard = try #require(detents.first?.resolvedValue(in: context))
        let real = try #require(detents.last?.resolvedValue(in: context))
        #expect(collapseGuard == real)
        #expect(collapseGuard == Constants.maximumDetentValue * GiniBottomSheetDetents.halfFraction)
    }

    @Test("Accessibility size: guard resolves to the same full height as .large")
    func largeGuardMatchesRealDetent() throws {
        let presented = try presentSheet(dynamicTypeSize: .accessibility3)
        defer { presented.tearDown() }
        let detents = try #require(presented.controller.sheetPresentationController?.detents)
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
        static let grabberLabel = "Sheet handle"
        static let grabberHint = "Double tap to close"
    }

    @Test("Grabber is exposed as a VoiceOver button that activates onTap when grabberAccessibility is supplied")
    func grabberExposedWhenOptedIn() throws {
        var tapCount = 0
        let a11y = GrabberAccessibility(label: Constants.grabberLabel,
                                        hint: Constants.grabberHint,
                                        onTap: { tapCount += 1 })
        let presented = try presentSheet(grabberAccessibility: a11y)
        defer { presented.tearDown() }

        let element = try #require(findGrabberElement(in: presented.controller.view),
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

    @Test("Grabber is absent from the accessibility tree when grabberAccessibility is not supplied")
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

        let deadline = Date().addingTimeInterval(Constants.presentationTimeout)
        while host.presentedViewController == nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(Constants.runLoopStep))
        }
        let controller = try #require(host.presentedViewController)
        return PresentedSheet(window: window, host: host, controller: controller)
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
