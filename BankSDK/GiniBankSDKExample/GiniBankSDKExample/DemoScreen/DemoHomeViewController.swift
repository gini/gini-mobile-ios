//
//  DemoHomeViewController.swift
//  GiniBankSDKExample
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import SwiftUI
import UIKit

/**
 UIKit entry point for the SwiftUI demo home screen.

 Mirrors the surface of the XIB-based `DemoViewController` (`delegate`, `clientId`) so
 `AppCoordinator` can swap between the two without changing its wiring.
 */
final class DemoHomeViewController: UIHostingController<DemoHomeView> {

    private let viewModel: DemoHomeViewModel

    /** Receives every user intent of the home screen; forwarded to the view model. */
    weak var delegate: DemoViewControllerDelegate? {
        get { viewModel.delegate }
        set { viewModel.delegate = newValue }
    }

    /** Creates the screen with the client id shown in the meta-information footer. */
    init(clientId: String?) {
        let viewModel = DemoHomeViewModel(clientId: clientId)
        self.viewModel = viewModel
        super.init(rootView: DemoHomeView(viewModel: viewModel))
    }

    /** Storyboard/XIB loading is not supported; this screen is created programmatically only. */
    @MainActor required dynamic init?(coder aDecoder: NSCoder) {
        return nil
    }

    /**
     Refreshes the recent-transactions list after a Photo Payment or an attachment change.
     Every flow is presented `.overFullScreen`, so `viewWillAppear` never fires on dismissal and
     the coordinator calls this explicitly instead.
     */
    func reloadTransactions() {
        viewModel.reloadTransactions()
    }
}
