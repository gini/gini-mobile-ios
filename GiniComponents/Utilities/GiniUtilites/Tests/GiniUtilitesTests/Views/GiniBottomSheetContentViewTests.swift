//
//  GiniBottomSheetContentViewTests.swift
//  GiniUtilitesTests
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Testing
import UIKit
@testable import GiniUtilites

@Suite("GiniBottomSheetContentView — VoiceOver page scroll")
@MainActor
struct GiniBottomSheetContentViewTests {

    @Test("Every scroll direction is consumed so it never reaches the sheet presentation controller",
          arguments: [UIAccessibilityScrollDirection.up, .down, .left, .right, .next, .previous])
    func consumesEveryScrollDirection(direction: UIAccessibilityScrollDirection) {
        let view = GiniBottomSheetContentView()

        #expect(view.accessibilityScroll(direction))
    }

    @Test("A plain UIView does not consume the scroll, which is what lets it bubble to UIKit's sheet layer")
    func plainViewDoesNotConsumeScroll() {
        #expect(!UIView().accessibilityScroll(.up))
    }
}
