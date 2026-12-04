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

/**
 Manual `UISheetPresentationControllerDetentResolutionContext` conformance so guard and real
 detents can be resolved outside a live presentation.
 */
private final class FixedDetentResolutionContext: NSObject, UISheetPresentationControllerDetentResolutionContext {
    let containerTraitCollection: UITraitCollection = UITraitCollection(verticalSizeClass: .regular)
    let maximumDetentValue: CGFloat

    init(maximumDetentValue: CGFloat) {
        self.maximumDetentValue = maximumDetentValue
    }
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

    @Test("configureBottomSheet with large detent installs .large behind a collapse guard")
    func configureWithLargeDetentInstallsLargeDetent() throws {
        let sheetController = BottomSheetHostViewController()

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: true)

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.detents.count == 2)
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        #expect(presentationController.detents.last?.identifier == .large)
        #expect(presentationController.selectedDetentIdentifier == .large)
    }

    @Test("configureBottomSheet with full-screen landscape mode installs .medium behind a collapse guard")
    func configureWithFullScreenLandscapeInstallsMediumDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = true

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.detents.count == 2)
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        #expect(presentationController.detents.last?.identifier == .medium)
        #expect(presentationController.selectedDetentIdentifier == .medium)
    }

    @Test("configureBottomSheet default configuration installs a custom half-screen detent behind a collapse guard")
    func configureDefaultInstallsCustomHalfScreenDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.shouldShowInFullScreenInLandscapeMode = false

        sheetController.configureBottomSheet(shouldIncludeLargeDetent: false)

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.detents.count == 2)
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
        let identifier = try #require(presentationController.detents.last?.identifier)
        #expect(identifier != .medium)
        #expect(identifier != .large)
        #expect(presentationController.selectedDetentIdentifier == identifier)
    }

    // MARK: - Collapse guard

    @Test("Collapse guard resolves to the same height as the real detent",
          arguments: [true, false])
    func collapseGuardMatchesRealDetentHeight(shouldIncludeLargeDetent: Bool) throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.configureBottomSheet(shouldIncludeLargeDetent: shouldIncludeLargeDetent)
        let presentationController = try #require(sheetController.sheetPresentationController)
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

        presentationController.setSingleDetent(inactive)

        #expect(presentationController.detents.first?.resolvedValue(in: context) == 640)
    }

    // MARK: - updateBottomSheetHeight

    @Test("updateBottomSheetHeight installs and selects the customHeight detent")
    func updateHeightInstallsAndSelectsCustomDetent() throws {
        let sheetController = BottomSheetHostViewController()
        sheetController.configureBottomSheet()

        sheetController.updateBottomSheetHeight(300)

        let presentationController = try #require(sheetController.sheetPresentationController)
        #expect(presentationController.detents.count == 2)
        let expectedIdentifier = UISheetPresentationController.Detent.Identifier("customHeight")
        #expect(presentationController.detents.first?.identifier == UISheetPresentationController.collapseGuardDetentIdentifier)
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
