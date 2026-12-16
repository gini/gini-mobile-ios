//
//  AppCoordinator.swift
//  Example Swift
//
//  Created by Nadya Karaban on 18.02.21.
//

import UIKit
import GiniCaptureSDK
import GiniBankAPILibrary
import GiniBankSDK
import AppTrackingTransparency
import AdSupport

final class AppCoordinator: NSObject, Coordinator {
        
    var childCoordinators: [Coordinator] = []
    fileprivate let window: UIWindow
    fileprivate var screenAPIViewController: UIViewController?
    
    /** Set to `false` to fall back to the XIB-based `DemoViewController`. */
    private static let usesSwiftUIDemoScreen = true

    var rootViewController: UIViewController {
        return Self.usesSwiftUIDemoScreen ? demoHomeViewController : demoViewController
    }
    lazy var demoViewController: DemoViewController = {
        let viewController = DemoViewController()
        viewController.delegate = self
        viewController.clientId = self.client.id
        return viewController
    }()
    lazy var demoHomeViewController: DemoHomeViewController = {
        let viewController = DemoHomeViewController(clientId: self.client.id)
        viewController.delegate = self
        return viewController
    }()

    private let transactionListStore = TransactionListStore()

    /** The SwiftUI home screen when it is the active root, so refreshes never instantiate it needlessly. */
    private var activeDemoHomeViewController: DemoHomeViewController? {
        rootViewController as? DemoHomeViewController
    }

    /**
     SDK instance used to load transaction documents from the home screen.
     Built on demand from the current client and API environment, so documents captured against
     stage or with credentials edited in Settings resolve correctly.
     */
    private func makeTransactionDocsBankSDK() -> GiniBank {
        let apiLib = GiniBankAPI.Builder(client: client,
                                         api: apiEnvironment.api,
                                         userApi: apiEnvironment.userApi).build()
        return GiniBank(with: apiLib)
    }

    private var extractions: [Extraction] = []

    lazy var configuration: GiniBankConfiguration = {
        let configuration = GiniBankConfiguration.shared
        configuration.debugModeOn = true
        configuration.fileImportSupportedTypes = .pdf_and_images
        configuration.openWithEnabled = true
        configuration.qrCodeScanningEnabled = true
        configuration.multipageEnabled = true
        configuration.flashToggleEnabled = true
        configuration.fraudWarningEnabled = true
        configuration.localizedStringsTableName = "LocalizableCustomName"
        configuration.customDocumentValidations = { document in
            // As an example of custom document validation, we add a more strict check for file size
            let maxFileSize = 5 * 1024 * 1024
            if document.data.count > maxFileSize {
                let error = CustomDocumentValidationError(message: "Diese Datei ist leider größer als 5MB")
                return CustomDocumentValidationResult.failure(withError: error)
            }
            return CustomDocumentValidationResult.success()
        }
		// Note: more examples of how the GiniBankConfiguration options can be configured can be found
        // in SettingsViewController

        // NOTE: if you use customResourceProvider please initialise it before adding custom implementation for the Gini buttons
//        let customProvider = GiniBankCustomResourceProvider()
//        configuration.customResourceProvider = customProvider
        
        // Custom Network Provider can be enabled in Settings > General UI Customization
        // Or programmatically with: configuration.customNetworkProvider = ExampleHTTPClientProvider()
        
        // 1. primaryButtonConfiguration
        // 2. secondaryButtonConfiguration
        // 3. transparentButtonConfiguration
        // 4. cameraControlButtonConfiguration
        // 5. addPageButtonConfiguration
        // See here an example
//        configuration.primaryButtonConfiguration = ButtonConfiguration(backgroundColor: .GiniBank.warning3,
//                                                                       borderColor: .GiniBank.dark6,
//                                                                       titleColor: .green,
//                                                                       shadowColor: .GiniBank.warning2,
//                                                                       cornerRadius: 16,
//                                                                       borderWidth: 3,
//                                                                       shadowRadius: 8,
//                                                                       withBlurEffect: false)
    // If you need to scale your font please use our method `scaledFont()`. Please, find the example below.
//    let customFontToBeScaled = UIFont.scaledFont(UIFont(name: "Avenir", size: 20) ?? UIFont.systemFont(ofSize: 7, weight: .regular), textStyle: .caption1)
//    configuration.updateFont(customFontToBeScaled, for: .caption1)
        
    // If you would like to pass us already scaled font.
//    let customScaledFont = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: UIFont.systemFont(ofSize: 28))
//    configuration.updateFont(customScaledFont, for: .caption2)

       return configuration
    }()
    
    private lazy var client: Client = apiEnvironment == .stage
        ? CredentialsManager.fetchStageClientFromBundle()
        : CredentialsManager.fetchClientFromBundle()
    private var documentMetadata: Document.Metadata?
    private let documentMetadataBranchId = "GVLExampleIOS"
    private let documentMetadataAppFlowKey = "AppFlow"
    private let groupName = "group.bank.extension.test"
    private let imageDataKey = "imageData"
	private var settingsButtonStates: SettingsButtonStates?
	private var documentValidationsState: DocumentValidationsState?
    private var apiEnvironment: APIEnvironment = ExampleAppUserDefaultsStorage.currentAPIEnvironment
    private var enablePinningSDK: Bool = ExampleAppUserDefaultsStorage.enablePinningSDK

    init(window: UIWindow) {
        self.window = window
        super.init()
        print("------------------------------------\n\n",
              "📸 Gini Capture SDK for iOS (\(GiniCapture.versionString))\n\n",
            "      - Client id:  \(client.id)\n",
            "      - Client email domain:  \(client.domain)",
            "\n\n------------------------------------\n")
    }
    
    func start() {
        self.showDemoScreen()
    }
    
    func processExternalDocument(withUrl url: URL, sourceApplication: String?) {
        let captureConfiguration = configuration.captureConfiguration()
        // 1. Build the document
        let documentBuilder = GiniCaptureDocumentBuilder(documentSource: .appName(name: sourceApplication))
        documentBuilder.importMethod = .openWith
        
        documentBuilder.build(with: url) { [weak self] (document) in
            guard let self = self else { return }

            // When a document is imported with "Open with", a dialog allowing to choose between both APIs
            // is shown in the main screen. Therefore it needs to go to the main screen if it is not there yet.
            self.popToRootViewControllerIfNeeded()
            
            // 2. Validate the document
            if let document = document {
                do {
                    try GiniCapture.validate(document,
                                             withConfig: captureConfiguration)
                    // waiting one second for controllers to dismiss, and we can't use swift concurrency in ios 12 for `popToRootViewControllerIfNeeded`
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        self.showOpenWithSwitchDialog(
                            for: [GiniCapturePage(document: document, error: nil)])
                    }
                } catch  {
                    self.rootViewController.showErrorDialog(for: error, positiveAction: nil)
                }            // When a document is imported with "Open with", a dialog allowing to choose between both APIs
                // is shown in the main screen. Therefore it needs to go to the main screen if it is not there yet.

            }
        }
    }
    
    func processExternalDocumentFromPhotos(withUrl url: URL, sourceApplication: String?) {
        let captureConfiguration = configuration.captureConfiguration()
        // 1. Build the document
        let documentBuilder = GiniCaptureDocumentBuilder(documentSource: .appName(name: sourceApplication))
        documentBuilder.importMethod = .openWith
        
        // Get saved imageData which was save in the extension from the group extension UserDefaults
        // Build document with imageData because it's not possible to do it for the url from Photos
        if let userDefaults = UserDefaults(suiteName: groupName) {
            if let data = userDefaults.value(forKey: imageDataKey) {
             if let doc = documentBuilder.build(with: data as! Data, fileName: "image") {
                     // When a document is imported with "Open with", a dialog allowing to choose between both APIs
                     // is shown in the main screen. Therefore it needs to go to the main screen if it is not there yet.

                     self.popToRootViewControllerIfNeeded()
                     do {
                         try GiniCapture.validate(doc,
                                                  withConfig: captureConfiguration)
                         // waiting one second for controllers to dismiss, and we can't use swift concurrency in ios 12 for `popToRootViewControllerIfNeeded`
                         DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                             self?.showOpenWithSwitchDialog(
                                for: [GiniCapturePage(document: doc, error: nil)])
                         }
                     } catch  {
                         self.rootViewController.showErrorDialog(for: error, positiveAction: nil)
                     }
                 }
            }
        }
    }
    
	func displayOpenWithAlertView() {
		let alert = UIAlertController(title: "Feature is disabled",
									  message: "`Open with` feature is currently disabled. \n If you want to test this, please enable it in Gini configuration!",
									  preferredStyle: .alert)
		
		let ok = UIAlertAction(title: DemoScreenStrings.alertOk.localized, style: .default) { _ in
			self.rootViewController.dismiss(animated: true)
		}

		alert.addAction(ok)
		// preferredAction must be set after addAction
		alert.preferredAction = ok
		rootViewController.present(alert, animated: true)
	}
	
    fileprivate func showDemoScreen() {
        self.window.rootViewController = rootViewController
        self.window.makeKeyAndVisible()
		setSettingsButtonStates()
		setDocumentValidationsState()
    }
	
	fileprivate func setSettingsButtonStates() {
        let primaryButtonState = SettingsButtonStates.ButtonState(configuration: configuration.primaryButtonConfiguration,
                                                                  isSwitchOn: false,
                                                                  type: .primary)
        let secondaryButtonState = SettingsButtonStates.ButtonState(configuration: configuration.secondaryButtonConfiguration,
                                                                    isSwitchOn: false,
                                                                    type: .secondary)
        let transparentButtonState = SettingsButtonStates.ButtonState(configuration: configuration.transparentButtonConfiguration,
                                                                      isSwitchOn: false,
                                                                      type: .transparent)
        let cameraControlButtonState = SettingsButtonStates.ButtonState(configuration: configuration.cameraControlButtonConfiguration,
                                                                        isSwitchOn: false,
                                                                        type: .cameraControl)
        let addPageButtonState = SettingsButtonStates.ButtonState(configuration: configuration.addPageButtonConfiguration,
                                                                  isSwitchOn: false,
                                                                  type: .addPage)
		settingsButtonStates = SettingsButtonStates(primaryButtonState: primaryButtonState,
													secondaryButtonState: secondaryButtonState,
													transparentButtonState: transparentButtonState,
													cameraControlButtonState: cameraControlButtonState,
													addPageButtonState: addPageButtonState)
	}
    
	fileprivate func setDocumentValidationsState() {
		documentValidationsState = DocumentValidationsState(validations: configuration.customDocumentValidations,
															isSwitchOn: false)
	}
	
    fileprivate func showScreenAPI(with pages: [GiniCapturePage]? = nil) {
        // Uncomment this to test the tracking permission view and
        // simulate scenario when the user denieds the permissions and Gini analytics is not enabled
        // requestTrackingPermission()

        documentMetadata = Document.Metadata(branchId: documentMetadataBranchId,
                                             additionalHeaders: [documentMetadataAppFlowKey: "ScreenAPI"])
        let screenAPICoordinator = ScreenAPICoordinator(apiEnvironment: apiEnvironment,
                                                        enablePinningSDK: enablePinningSDK,
                                                        configuration: configuration,
                                                        importedDocuments: pages?.map { $0.document },
                                                        client: client,
                                                        documentMetadata: documentMetadata)
        screenAPICoordinator.delegate = self
        screenAPICoordinator.start()
	
        add(childCoordinator: screenAPICoordinator as Coordinator)
		screenAPICoordinator.rootViewController.modalPresentationStyle = .overFullScreen
		screenAPICoordinator.rootViewController.modalTransitionStyle = .coverVertical
        rootViewController.present(screenAPICoordinator.rootViewController, animated: true)
    }
    
    fileprivate func requestTrackingPermission () {
        // Request tracking permission when the view loads
        requestTrackingPermission { isTrackingEnabled in
            if isTrackingEnabled {
                print("Tracking is enabled")
            } else {
                print("Tracking is disabled")
            }
        }
    }

    fileprivate func requestTrackingPermission(completion: @escaping (Bool) -> Void) {
        ATTrackingManager.requestTrackingAuthorization { status in
            switch status {
                case .authorized:
                    completion(true)
                case .denied, .restricted, .notDetermined:
                    completion(false)
                @unknown default:
                    completion(false)
            }
        }
    }

    fileprivate func showSettings() {
		guard let settingsButtonStates = settingsButtonStates,
			  let documentValidationsState = documentValidationsState else { return }
        let settingsViewController = SettingsViewController(enablePinningSDK: enablePinningSDK,
                                                            giniConfiguration: configuration,
                                                            settingsButtonStates: settingsButtonStates,
                                                            documentValidationsState: documentValidationsState)
		settingsViewController.delegate = self
		settingsViewController.modalPresentationStyle = .overFullScreen
		settingsViewController.modalTransitionStyle = .coverVertical
		rootViewController.present(settingsViewController, animated: true)
    }

    fileprivate func showOpenWithSwitchDialog(for pages: [GiniCapturePage]) {
        let title = NSLocalizedStringPreferredFormat("import.data.title", comment: "Import data")
        let description = NSLocalizedStringPreferredFormat("import.data.description",
                                                           comment: "Import data description")
        let startButtonTitle = NSLocalizedStringPreferredFormat("import.startButtonTitle",
                                                                 comment: "Yes")
        let cancelButtonTitle = NSLocalizedStringPreferredFormat("import.cancelButtonTitle",
                                                                 comment: "No")
        let alertViewController = UIAlertController(title: title, message: description, preferredStyle: .alert)

        let startAction = UIAlertAction(title: startButtonTitle, style: .default) { [weak self] _ in
            self?.showScreenAPI(with: pages)
        }
        alertViewController.addAction(startAction)
        alertViewController.addAction(UIAlertAction(title: cancelButtonTitle, style: .default) { _ in
            alertViewController.dismiss(animated: true)
        })
        // preferredAction must be set after addAction
        alertViewController.preferredAction = startAction

        rootViewController.present(alertViewController, animated: true)
    }

    fileprivate func showExternalDocumentNotValidDialog() {
        let title = NSLocalizedStringPreferredFormat("import.data.error.title", comment: "Import error")
        let description = NSLocalizedStringPreferredFormat("import.data.error.description",
                                                           comment: "Import error description")

        let alertViewController = UIAlertController(title: title, message: description, preferredStyle: .alert)
        let okAction = UIAlertAction(title: DemoScreenStrings.alertOk.localized, style: .default) { _ in
            alertViewController.dismiss(animated: true)
        }
        alertViewController.addAction(okAction)
        // preferredAction must be set after addAction
        alertViewController.preferredAction = okAction

        rootViewController.present(alertViewController, animated: true)
    }
    
    fileprivate func popToRootViewControllerIfNeeded() {
        self.childCoordinators.forEach { coordinator in
            // there can be another controller presented, like action sheet or document picker
            coordinator.rootViewController.presentedViewController?.dismiss(animated: false)
            coordinator.rootViewController.dismiss(animated: true)
            self.remove(childCoordinator: coordinator)
        }
    }
}

// MARK: - DemoViewControllerDelegate

extension AppCoordinator: DemoViewControllerDelegate {
    func didSelectEntryPoint(_ entryPoint: GiniCaptureSDK.GiniConfiguration.GiniEntryPoint, selfDealloc: Bool) {
        GiniBankConfiguration.shared.entryPoint = entryPoint
        if selfDealloc {
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(2)) {
                GiniBank.closeCurrentSDK()
            }
        }
        showScreenAPI()
    }
	
	func didSelectSettings() {
		showSettings()
	}

    func didTapTransactionList() {
        let transactionListViewController = TransactionListViewController()
        transactionListViewController.onDismiss = { [weak self] in
            self?.activeDemoHomeViewController?.reloadTransactions()
        }
        let navigationController = UINavigationController(rootViewController: transactionListViewController)
        navigationController.modalPresentationStyle = .overFullScreen
        navigationController.modalTransitionStyle = .coverVertical
        rootViewController.present(navigationController, animated: true)
    }

    func didSelectTransaction(_ transaction: Transaction) {
        let navigationController = UINavigationController()
        let transactionDocsDataCoordinator = GiniBankConfiguration.shared.transactionDocsDataCoordinator
        transactionDocsDataCoordinator.presentingViewController = navigationController
        transactionDocsDataCoordinator.setTransactions(transactionListStore.loadTransactions().map { transaction in
            GiniTransaction(identifier: transaction.identifier,
                            transactionDocs: transaction.attachments.map { attachment in
                                GiniTransactionDoc(documentId: attachment.documentId,
                                                   originalFileName: attachment.filename)
                            })
        })
        transactionDocsDataCoordinator.setSelectedTransaction(transaction.identifier)
        // setSelectedTransaction must be called before handleTransactionDocsDataLoading
        if let firstAttachment = transaction.attachments.first {
            makeTransactionDocsBankSDK().handleTransactionDocsDataLoading(for: firstAttachment.documentId)
        }

        let detailsViewController = TransactionDetailsViewController()
        detailsViewController.transactionData = transaction
        detailsViewController.delegate = self
        let cancelButton = GiniBarButton(ofType: .cancel)
        cancelButton.addAction(self, #selector(dismissTransactionDetails))
        detailsViewController.navigationItem.leftBarButtonItem = cancelButton.barButton

        navigationController.viewControllers = [detailsViewController]
        navigationController.modalPresentationStyle = .overFullScreen
        navigationController.modalTransitionStyle = .coverVertical
        rootViewController.present(navigationController, animated: true)
    }

    @objc private func dismissTransactionDetails() {
        rootViewController.dismiss(animated: true) { [weak self] in
            self?.activeDemoHomeViewController?.reloadTransactions()
        }
    }
}

extension AppCoordinator: TransactionDetailsViewDelegate {
    func transactionDetailsViewDidUpdate(_ transaction: Transaction) {
        var transactions = transactionListStore.loadTransactions()
        if let index = transactions.firstIndex(where: { $0.identifier == transaction.identifier }) {
            transactions[index] = transaction
            transactionListStore.save(transactions)
        }
        activeDemoHomeViewController?.reloadTransactions()
    }
}

extension AppCoordinator: SettingsViewControllerDelegate {
    func didTapCloseButton() {
		rootViewController.dismiss(animated: true)
		GiniBank.setConfiguration(configuration)
    }

    func didTapSaveCredentialsButton(clientId: String, clientSecret: String) {
        client.id = clientId
        client.secret = clientSecret
    }

    func didSelectAPIEnvironment(apiEnvironment: APIEnvironment) {
        self.apiEnvironment = apiEnvironment
    }

    func didSelectPinningSDK(_ enablePinningSDK: Bool) {
        self.enablePinningSDK = enablePinningSDK
        ExampleAppUserDefaultsStorage.enablePinningSDK = enablePinningSDK
    }
}

// MARK: ScreenAPICoordinatorDelegate

extension AppCoordinator: ScreenAPICoordinatorDelegate {
    func didRequestRescan(coordinator: ScreenAPICoordinator) {
        coordinator.rootViewController.dismiss(animated: false)
        self.remove(childCoordinator: coordinator as Coordinator)
        showScreenAPI()
    }
    
    func screenAPIShouldRestart(coordinator: ScreenAPICoordinator) {
        coordinator.rootViewController.dismiss(animated: false)
        coordinator.start()
        rootViewController.present(coordinator.rootViewController, animated: false)
    }
    
    func screenAPI(coordinator: ScreenAPICoordinator, didFinish: ()) {
        coordinator.rootViewController.dismiss(animated: true) { [weak self] in
            self?.activeDemoHomeViewController?.reloadTransactions()
        }
        self.remove(childCoordinator: coordinator as Coordinator)
    }
}
