//
//  GiniBottomSheetPresentableTests.swift
//  GiniUtilitesTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//
//  Covers GiniBottomSheetPresentable: configureBottomSheet detent and grabber
//  configuration, updateBottomSheetHeight custom detents, and the
//  presentAsBottomSheet accessibility side effects.

import Testing
import UIKit
@testable import GiniUtilites

/// Manual conformer used as the system under test (no third-party mocks).
private final class BottomSheetHostViewController: UIViewController, GiniBottomSheetPresentable {
    var shouldShowDragIndicator: Bool = true
    var shouldShowInFullScreenInLandscapeMode: Bool = false
}

/// Spy presenter that records the presentation request and invokes the
/// completion synchronously — real UIKit presentation never completes in an
/// unhosted test bundle, so awaiting it would hang the suite.
private final class SpyPresenterViewController: UIViewController {
    private(set) var presentedController: UIViewController?

    override func present(_ viewControllerToPresent: UIViewController,
                          animated flag: Bool,
                          completion: (() -> Void)? = nil) {
        presentedController = viewControllerToPresent
        completion?()
    }
}

@Suite("GiniBottomSheetPresentable — sheet configuration and presentation")
@MainActor
struct GiniBottomSheetPresentableTests {

    // MARK: - configureBottomSheet

    @Test("configureBottomSheet sets the modal presentation style to pageSheet")
    func configureSetsPageSheetPresentationStyle() {
        let sheetController = BottomSheetHostViewController()

        sheetController.configureBottomSheet()

        #expect(sheetController.modalPresentationStyle == .pageSheet)
    }

    @Test("configureBottomSheet applies the drag indicator preference to the grabber",
          arguments: [true, false])
    func configureAppliesGrabberPreference(shouldShowDragIndicator: Bool) throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowDragIndicator = shouldShowDragIndicator

        sheetController.configureBottomSheet()

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.prefersGrabberVisible == shouldShowDragIndicator)
        #expect(presentationController.prefersScrollingExpandsWhenScrolledToEdge == false)
    }

    @Test("configureBottomSheet sets edge attachment opposite to the full-screen-landscape flag",
          arguments: [true, false])
    func configureAppliesEdgeAttachment(shouldShowInFullScreenInLandscapeMode: Bool) throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = shouldShowInFullScreenInLandscapeMode

        sheetController.configureBottomSheet()

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.prefersEdgeAttachedInCompactHeight == !shouldShowInFullScreenInLandscapeMode)
    }

    @Test("configureBottomSheet with large detent installs a single .large detent without VoiceOver")
    func configureWithLargeDetentInstallsLargeDetent() throws {
        let sheetController = BottomSheetHostViewController()

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: true)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetentLayout(presentationController)
        #expect(presentationController.detents.last?.identifier == .large)
    }

    @Test("configureBottomSheet with full-screen landscape mode installs a single .medium detent without VoiceOver")
    func configureWithFullScreenLandscapeInstallsMediumDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = true

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetentLayout(presentationController)
        #expect(presentationController.detents.last?.identifier == .medium)
    }

    @Test("configureBottomSheet default configuration installs a single custom half-screen detent without VoiceOver")
    func configureDefaultInstallsCustomHalfScreenDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = false

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetentLayout(presentationController)
        let identifier = try #require(presentationController.detents.last?.identifier)
        #expect(identifier != .medium)
        #expect(identifier != .large)
    }

    // MARK: - Collapse guard gate (PP-4141 crash on iOS 16, PP-4158 regression on iOS 27)

    /// `true` on iOS 16, the only runtime where `needsCollapseGuard` can return `true`.
    private nonisolated static var isIOS16: Bool {
        if #available(iOS 17, *) { return false }
        return true
    }

    /// Asserts the detent layout `configureBottomSheet` produces on the current runtime. The
    /// simulator runs without VoiceOver, so the guard is absent and `detents` holds the real detent.
    private func expectSingleDetentLayout(_ presentationController: UISheetPresentationController) {
        if UISheetPresentationController.needsCollapseGuard() {
            #expect(presentationController.detents.count == 2)
            #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        } else {
            #expect(presentationController.detents.count == 1)
        }
    }

    @Test("needsCollapseGuard is true only on iOS 16 with VoiceOver running",
          arguments: [true, false])
    func needsCollapseGuardRequiresIOS16AndVoiceOver(isVoiceOverRunning: Bool) {
        let needsGuard = UISheetPresentationController.needsCollapseGuard(isVoiceOverRunning: isVoiceOverRunning)

        #expect(needsGuard == (Self.isIOS16 && isVoiceOverRunning))
    }

    @Test("needsCollapseGuard defaults to the live VoiceOver state")
    func needsCollapseGuardDefaultFollowsVoiceOver() {
        let expected = UISheetPresentationController.needsCollapseGuard(isVoiceOverRunning: UIAccessibility.isVoiceOverRunning)

        #expect(UISheetPresentationController.needsCollapseGuard() == expected)
    }

    // MARK: - setSingleDetent without guard (iOS 17+, or VoiceOver off)

    @Test("setSingleDetent without the guard installs only the real detent and leaves the selection untouched")
    func setSingleDetentWithoutGuardInstallsSingleDetent() {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)

        presentationController.setSingleDetent(.large(), installsCollapseGuard: false)

        #expect(presentationController.detents.count == 1)
        #expect(presentationController.detents.first?.identifier == .large)
        #expect(presentationController.selectedDetentIdentifier == nil)
    }

    // MARK: - setSingleDetent with guard (iOS 16 + VoiceOver)

    @Test("setSingleDetent with the guard installs it in front of the real detent and selects the real detent")
    func setSingleDetentWithGuardInstallsCollapseGuard() {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)

        presentationController.setSingleDetent(.large(), installsCollapseGuard: true)

        #expect(presentationController.detents.count == 2)
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        #expect(presentationController.detents.last?.identifier == .large)
        #expect(presentationController.selectedDetentIdentifier == .large)
    }

    @Test("Collapse guard resolves to the same height as the real detent")
    func collapseGuardMatchesRealDetentHeight() throws {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)
        let real = UISheetPresentationController.Detent.custom { context in context.maximumDetentValue / 2 }
        let context = FixedDetentResolutionContext(maximumDetentValue: 800)

        presentationController.setSingleDetent(real, installsCollapseGuard: true)

        let collapseGuard = try #require(presentationController.detents.first)
        #expect(collapseGuard.resolvedValue(in: context) == real.resolvedValue(in: context))
        #expect(collapseGuard.resolvedValue(in: context) == 400)
    }

    @Test("Collapse guard falls back to the maximum detent value when the real detent is inactive")
    func collapseGuardFallsBackToMaximumWhenRealDetentInactive() {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)
        let inactive = UISheetPresentationController.Detent.custom(identifier: .init("inactive")) { _ in nil }
        let context = FixedDetentResolutionContext(maximumDetentValue: 640)

        presentationController.setSingleDetent(inactive, installsCollapseGuard: true)

        #expect(presentationController.detents.first?.resolvedValue(in: context) == 640)
    }

    // MARK: - updateBottomSheetHeight

    @Test("updateBottomSheetHeight installs and selects the customHeight detent")
    func updateHeightInstallsAndSelectsCustomDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.configureBottomSheet()

        sheetController.updateBottomSheetHeight(300)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetentLayout(presentationController)
        let expectedIdentifier = UISheetPresentationController.Detent.Identifier("customHeight")
        #expect(presentationController.detents.last?.identifier == expectedIdentifier)
        #expect(presentationController.selectedDetentIdentifier == expectedIdentifier)
        let context = FixedDetentResolutionContext(maximumDetentValue: 800)
        #expect(presentationController.detents.first?.resolvedValue(in: context) == 300)
    }

    @Test("updateBottomSheetHeight re-applies the drag indicator preference",
          arguments: [true, false])
    func updateHeightReappliesGrabberPreference(shouldShowDragIndicator: Bool) throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowDragIndicator = shouldShowDragIndicator
        sheetController.configureBottomSheet()

        sheetController.updateBottomSheetHeight(240)

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.prefersGrabberVisible == shouldShowDragIndicator)
    }

    // MARK: - presentAsBottomSheet

    @Test("presentAsBottomSheet hides the presenter from accessibility and makes the sheet modal")
    func presentAsBottomSheetConfiguresAccessibility() {
        let presenter = SpyPresenterViewController()
        let sheetController = BottomSheetHostViewController()
        var completionCallCount = 0

        sheetController.presentAsBottomSheet(from: presenter,
                                             animated: false) {
            completionCallCount += 1
        }

        #expect(presenter.presentedController === sheetController)
        #expect(sheetController.modalPresentationStyle == .pageSheet)
        #expect(presenter.view.accessibilityElementsHidden == true)
        #expect(sheetController.view.accessibilityViewIsModal == true)
        #expect(completionCallCount == 1)
    }
}
