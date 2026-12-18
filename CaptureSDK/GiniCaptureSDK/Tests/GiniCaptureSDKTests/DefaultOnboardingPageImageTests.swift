//
//  DefaultOnboardingPageImageTests.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import Testing
import UIKit
@testable import GiniCaptureSDK

/**
 Verifies that every default onboarding page resolves its illustration from the SDK's asset catalog.

 Complements the onboarding UI tests (`GiniOnboardingScreenUITest`): `OnboardingImageView` stays in the
 accessibility tree even when its `icon` is `nil`, so a UI test cannot tell a missing asset apart from a
 loaded one.
 */
@Suite("DefaultOnboardingPage – illustration assets")
struct DefaultOnboardingPageImageTests {

    private static let defaultPages: [DefaultOnboardingPage] = [.flatPaper,
                                                                .lighting,
                                                                .multipage,
                                                                .qrcode]

    @Test("Default onboarding page image loads via UIImageNamedPreferred",
          arguments: defaultPages)
    func defaultOnboardingPageImageLoads(page: DefaultOnboardingPage) {
        let image = UIImageNamedPreferred(named: page.imageName)

        #expect(image != nil, "Missing onboarding illustration asset '\(page.imageName)'")
    }
}
