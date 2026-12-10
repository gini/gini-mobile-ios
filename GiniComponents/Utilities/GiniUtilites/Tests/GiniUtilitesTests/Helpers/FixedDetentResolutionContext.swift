//
//  FixedDetentResolutionContext.swift
//  GiniUtilitesTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit

/**
 Manual `UISheetPresentationControllerDetentResolutionContext` conformance so guard and real
 detents can be resolved outside a live presentation, with a fixed maximum height.
 */
final class FixedDetentResolutionContext: NSObject, UISheetPresentationControllerDetentResolutionContext {
    let containerTraitCollection = UITraitCollection(verticalSizeClass: .regular)
    let maximumDetentValue: CGFloat

    init(maximumDetentValue: CGFloat) {
        self.maximumDetentValue = maximumDetentValue
    }
}
