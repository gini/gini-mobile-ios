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

    @Test("configureBottomSheet with large detent installs .large as the real detent")
    func configureWithLargeDetentInstallsLargeDetent() throws {
        let sheetController = BottomSheetHostViewController()

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: true)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetent(presentationController, realIdentifier: .large)
    }

    @Test("configureBottomSheet with full-screen landscape mode installs .medium as the real detent")
    func configureWithFullScreenLandscapeInstallsMediumDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = true

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        expectSingleDetent(presentationController, realIdentifier: .medium)
    }

    @Test("configureBottomSheet default configuration installs a custom half-screen detent as the real detent")
    func configureDefaultInstallsCustomHalfScreenDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = false

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        let identifier = try #require(presentationController.detents.last?.identifier)
        #expect(identifier != .medium)
        #expect(identifier != .large)
        expectSingleDetent(presentationController, realIdentifier: identifier)
    }

    // MARK: - Collapse guard

    @Test("Collapse guard is needed on iOS 16 only")
    func collapseGuardIsNeededOnIOS16Only() {
        if #available(iOS 17, *) {
            #expect(!UISheetPresentationController.needsCollapseGuard)
        } else {
            #expect(UISheetPresentationController.needsCollapseGuard)
        }
    }

    @Test("setSingleDetent without the guard installs the real detent alone and selects it",
          arguments: [UISheetPresentationController.Detent.large(), .medium()])
    func setSingleDetentWithoutGuardInstallsRealDetentOnly(detent: UISheetPresentationController.Detent) {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)

        presentationController.setSingleDetent(detent, installsCollapseGuard: false)

        #expect(presentationController.detents.count == 1)
        #expect(presentationController.detents.first?.identifier == detent.identifier)
        #expect(presentationController.selectedDetentIdentifier == detent.identifier)
    }

    @Test("setSingleDetent with the guard places it first and resolves it to the real detent's height",
          arguments: [UISheetPresentationController.Detent.large(), .medium()])
    func collapseGuardMatchesRealDetentHeight(detent: UISheetPresentationController.Detent) throws {
        let presentationController = UISheetPresentationController(presentedViewController: UIViewController(),
                                                                   presenting: nil)

        presentationController.setSingleDetent(detent, installsCollapseGuard: true)

        #expect(presentationController.detents.count == 2)
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        #expect(presentationController.detents.last?.identifier == detent.identifier)
        #expect(presentationController.selectedDetentIdentifier == detent.identifier)
        let collapseGuard = try #require(presentationController.detents.first)
        let real = try #require(presentationController.detents.last)
        let context = FixedDetentResolutionContext(maximumDetentValue: 800)
        #expect(collapseGuard.resolvedValue(in: context) == real.resolvedValue(in: context))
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

    /**
     Asserts the detent set `setSingleDetent` installs for the running OS: the real detent alone on
     iOS 17+, the collapse guard followed by the real detent on iOS 16 (PP-4158 / PP-4141).
     */
    private func expectSingleDetent(_ presentationController: UISheetPresentationController,
                                    realIdentifier: UISheetPresentationController.Detent.Identifier) {
        if UISheetPresentationController.needsCollapseGuard {
            #expect(presentationController.detents.count == 2)
            #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        } else {
            #expect(presentationController.detents.count == 1)
        }
        #expect(presentationController.detents.last?.identifier == realIdentifier)
        #expect(presentationController.selectedDetentIdentifier == realIdentifier)
    }

    // MARK: - updateBottomSheetHeight

    @Test("updateBottomSheetHeight installs and selects the customHeight detent")
    func updateHeightInstallsAndSelectsCustomDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.configureBottomSheet()

        sheetController.updateBottomSheetHeight(300)

        let presentationController = try #require(sheetController.sheetPresentationController)
        let expectedIdentifier = UISheetPresentationController.Detent.Identifier("customHeight")
        expectSingleDetent(presentationController, realIdentifier: expectedIdentifier)
        let context = FixedDetentResolutionContext(maximumDetentValue: 800)
        #expect(presentationController.detents.first?.resolvedValue(in: context) == 300)
        #expect(presentationController.detents.last?.resolvedValue(in: context) == 300)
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
