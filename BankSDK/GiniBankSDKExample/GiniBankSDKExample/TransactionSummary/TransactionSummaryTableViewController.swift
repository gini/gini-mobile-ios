//
//  TransactionSummaryTableViewController.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit
import GiniCaptureSDK
import GiniBankSDK

protocol TransactionSummaryTableViewControllerDelegate: AnyObject {
    /** "Transfer now": send the transfer summary and close the SDK. */
    func didTapDone()
    /** "Cancel": discard this result, close the SDK and return to the demo screen. */
    func didTapCancel()
}

/**
 "Review transfer" screen shown after analysis: the amount as a large header, every other
 extraction as a labelled field, the attachments (SEPA only) and a pinned "Transfer now" button.
 In the SEPA flow, fields listed in `editableFields` are editable; in the cross-border flow all are.
 */
final class TransactionSummaryTableViewController: UIViewController {

    weak var delegate: TransactionSummaryTableViewControllerDelegate?

    // MARK: - Private

    private let viewModel: TransactionSummaryViewModel
    private let transactionDocsDataCoordinator = GiniBankConfiguration.shared.transactionDocsDataCoordinator
    private var numberOfSections = 1

    private let tableView = UITableView(frame: .zero, style: .plain)
    private lazy var amountHeaderView = AmountHeaderView()
    private lazy var transferButton = makeTransferButton()
    private lazy var buttonContainerView = UIView()

    /** Item indices of the editable fields in display order, used for the "Next" key chain. */
    private lazy var editableItemIndices = viewModel.fieldItemIndices.filter { viewModel.items[$0].isEditable }

    /** - Parameter viewModel: Extraction rows to review; edits are written back through it. */
    init(viewModel: TransactionSummaryViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateNumberOfSections()
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(keyboardWillChangeFrame(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification,
                                               object: nil)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self,
                                                  name: UIResponder.keyboardWillChangeFrameNotification,
                                                  object: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GiniColor(light: .GiniBank.light2, dark: .GiniBank.dark2).uiColor()
        setupNavigationBar()
        setupTableView()
        setupTransferButton()
        setupAmountHeader()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutTableHeader()
    }

    // MARK: - Setup

    private func updateNumberOfSections() {
        let currentTransactionDocs = transactionDocsDataCoordinator.transactionDocs
        let newValue = (!viewModel.isCrossBorderPayment && !currentTransactionDocs.isEmpty) ? 2 : 1
        guard newValue != numberOfSections else { return }
        numberOfSections = newValue
        tableView.reloadData()
    }

    private func setupNavigationBar() {
        title = TransactionSummaryStrings.title.localized
        navigationItem.setHidesBackButton(true, animated: false)
        let cancelButton = UIBarButtonItem(title: TransactionSummaryStrings.cancel.localized,
                                           style: .plain,
                                           target: self,
                                           action: #selector(cancelTapped))
        cancelButton.accessibilityHint = TransactionSummaryStrings.cancelHint.localized
        navigationItem.leftBarButtonItem = cancelButton
        navigationItem.rightBarButtonItem = nil
    }

    private func setupTableView() {
        tableView.dataSource = self
        tableView.delegate = self
        tableView.estimatedRowHeight = Constants.estimatedRowHeight
        tableView.rowHeight = UITableView.automaticDimension
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.keyboardDismissMode = .interactive
        tableView.register(ExtractionResultCell.self)
        tableView.register(AttachmentsTableViewCell.self)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
    }

    private func setupTransferButton() {
        buttonContainerView.backgroundColor = view.backgroundColor
        buttonContainerView.translatesAutoresizingMaskIntoConstraints = false
        transferButton.translatesAutoresizingMaskIntoConstraints = false
        buttonContainerView.addSubview(transferButton)
        view.addSubview(buttonContainerView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: buttonContainerView.topAnchor),

            buttonContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            buttonContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            buttonContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            transferButton.leadingAnchor.constraint(equalTo: buttonContainerView.leadingAnchor,
                                                    constant: Constants.horizontalPadding),
            transferButton.trailingAnchor.constraint(equalTo: buttonContainerView.trailingAnchor,
                                                     constant: -Constants.horizontalPadding),
            transferButton.topAnchor.constraint(equalTo: buttonContainerView.topAnchor,
                                                constant: Constants.buttonVerticalPadding),
            transferButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                                                   constant: -Constants.buttonVerticalPadding),
            transferButton.heightAnchor.constraint(greaterThanOrEqualToConstant: Constants.buttonMinimumHeight)
        ])
    }

    private func makeTransferButton() -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = UIColor.GiniBank.accent1
        configuration.baseForegroundColor = UIColor.GiniBank.light1
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .headline)
            return attributes
        }
        configuration.title = TransactionSummaryStrings.transferNow.localized

        let button = UIButton(configuration: configuration)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.accessibilityIdentifier = TransactionSummaryAccessibilityIdentifiers.transferNowButton.rawValue
        button.addTarget(self, action: #selector(transferNowTapped), for: .touchUpInside)
        return button
    }

    private func setupAmountHeader() {
        guard let amountIndex = viewModel.amountItemIndex else {
            tableView.tableHeaderView = nil
            return
        }
        let item = viewModel.items[amountIndex]
        amountHeaderView.configure(title: item.title,
                                   rawValue: item.value,
                                   formattedValue: viewModel.formattedAmount(from: item.value),
                                   identifier: item.name,
                                   isEditable: item.isEditable)
        amountHeaderView.onValueChanged = { [weak self] newValue in
            guard let self else { return }
            viewModel.updateValue(at: amountIndex,
                                  value: newValue)
            amountHeaderView.update(formattedValue: viewModel.formattedAmount(from: newValue))
        }
        tableView.tableHeaderView = amountHeaderView
    }

    /** Table header views need an explicit frame; size it to the fitting height after each layout pass. */
    private func layoutTableHeader() {
        guard let header = tableView.tableHeaderView else { return }
        let targetSize = CGSize(width: tableView.bounds.width, height: UIView.layoutFittingCompressedSize.height)
        let height = header.systemLayoutSizeFitting(targetSize,
                                                    withHorizontalFittingPriority: .required,
                                                    verticalFittingPriority: .fittingSizeLevel).height
        if header.frame.height != height {
            header.frame = CGRect(x: 0, y: 0, width: tableView.bounds.width, height: height)
            tableView.tableHeaderView = header
        }
    }

    // MARK: - Keyboard

    /// The table ends where the pinned button starts, so the overlap is exactly the keyboard's intrusion into it.
    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0
        let curveRawValue = notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 0
        let keyboardTop = view.convert(frame, from: nil).minY
        let overlap = max(0, tableView.frame.maxY - keyboardTop)
        UIView.animate(withDuration: duration,
                       delay: 0,
                       options: UIView.AnimationOptions(rawValue: curveRawValue << 16)) {
            self.tableView.contentInset.bottom = overlap
            self.tableView.verticalScrollIndicatorInsets.bottom = overlap
        }
    }

    // MARK: - Actions

    @objc private func cancelTapped() {
        view.endEditing(true)
        delegate?.didTapCancel()
    }

    @objc private func transferNowTapped() {
        view.endEditing(true)
        delegate?.didTapDone()
    }

    private func item(at indexPath: IndexPath) -> (index: Int, item: ExtractionViewData)? {
        guard viewModel.fieldItemIndices.indices.contains(indexPath.row) else { return nil }
        let index = viewModel.fieldItemIndices[indexPath.row]
        return (index, viewModel.items[index])
    }

    /** Item index of the editable field after `itemIndex` in display order, if any. */
    private func nextEditableItemIndex(after itemIndex: Int) -> Int? {
        guard let position = editableItemIndices.firstIndex(of: itemIndex),
              editableItemIndices.indices.contains(position + 1) else {
            return nil
        }
        return editableItemIndices[position + 1]
    }
}

// MARK: - UITableViewDataSource

extension TransactionSummaryTableViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        numberOfSections
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? viewModel.fieldItemIndices.count : 1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 1 {
            let cell = tableView.dequeueReusableCell() as AttachmentsTableViewCell
            cell.configure(delegate: self)
            return cell
        }

        let cell = tableView.dequeueReusableCell() as ExtractionResultCell
        guard let (index, item) = item(at: indexPath) else { return cell }

        let hasNextEditable = nextEditableItemIndex(after: index) != nil
        cell.configure(title: item.title,
                       value: item.value,
                       identifier: item.name,
                       isEditable: item.isEditable,
                       returnKeyType: hasNextEditable ? .next : .done)
        cell.valueTextField.tag = index
        cell.valueTextField.delegate = self

        return cell
    }
}

// MARK: - UITextFieldDelegate

extension TransactionSummaryTableViewController: UITextFieldDelegate {
    func textField(_ textField: UITextField,
                   shouldChangeCharactersIn range: NSRange,
                   replacementString string: String) -> Bool {
        if let text = textField.text as NSString? {
            let newValue = text.replacingCharacters(in: range, with: string)
            viewModel.updateValue(at: textField.tag,
                                  value: newValue)
        }
        return true
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        guard let nextIndex = nextEditableItemIndex(after: textField.tag),
              let row = viewModel.fieldItemIndices.firstIndex(of: nextIndex) else {
            textField.resignFirstResponder()
            return true
        }

        /// The next row may be scrolled out of view, in which case its cell does not exist yet.
        let indexPath = IndexPath(row: row, section: 0)
        tableView.scrollToRow(at: indexPath, at: .none, animated: false)
        tableView.layoutIfNeeded()
        guard let nextCell = tableView.cellForRow(at: indexPath) as? ExtractionResultCell else {
            textField.resignFirstResponder()
            return true
        }
        nextCell.valueTextField.becomeFirstResponder()
        return true
    }
}

// MARK: - TransactionDocsViewDelegate

extension TransactionSummaryTableViewController: TransactionDocsViewDelegate {
    func transactionDocsViewDidUpdateContent(_ attachmentsView: TransactionDocsView) {
        updateNumberOfSections()
        tableView.reloadData()
    }
}

private extension TransactionSummaryTableViewController {
    enum Constants {
        static let estimatedRowHeight: CGFloat = 90
        static let horizontalPadding: CGFloat = 16
        static let buttonVerticalPadding: CGFloat = 12
        static let buttonMinimumHeight: CGFloat = 52
    }
}

/**
 Header of the "Review transfer" screen: the amount caption and the large, centered amount.
 Shows the localized currency string while idle and the raw extraction value while editing,
 so edits keep the `amount:currency` format the SDK expects.
 */
private final class AmountHeaderView: UIView, UITextFieldDelegate {

    var onValueChanged: ((String) -> Void)?

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .center
        label.textColor = GiniColor(light: .GiniBank.dark6, dark: .GiniBank.light6).uiColor()
        label.isAccessibilityElement = false
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let amountTextField: UITextField = {
        let field = UITextField()
        field.font = UIFont.preferredFont(forTextStyle: .largeTitle)
        field.adjustsFontForContentSizeCategory = true
        field.textAlignment = .center
        field.borderStyle = .none
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = Constants.minimumFontSize
        field.translatesAutoresizingMaskIntoConstraints = false
        return field
    }()

    private var rawValue = ""
    private var formattedValue: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        amountTextField.delegate = self
        amountTextField.addTarget(self, action: #selector(editingChanged), for: .editingChanged)
        addSubview(titleLabel)
        addSubview(amountTextField)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: Constants.topPadding),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Constants.horizontalPadding),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Constants.horizontalPadding),

            amountTextField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: Constants.spacing),
            amountTextField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Constants.horizontalPadding),
            amountTextField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Constants.horizontalPadding),
            amountTextField.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Constants.bottomPadding),
            amountTextField.heightAnchor.constraint(greaterThanOrEqualToConstant: Constants.minimumTapTarget)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /**
     - Parameters:
       - title: Caption above the amount.
       - rawValue: Extraction value in `amount:currency` form.
       - formattedValue: Localized rendering of `rawValue`; `nil` shows the raw value.
       - identifier: Raw extraction name, used as the field's accessibility identifier.
       - isEditable: Whether the user may change the amount.
     */
    func configure(title: String,
                   rawValue: String,
                   formattedValue: String?,
                   identifier: String?,
                   isEditable: Bool) {
        self.rawValue = rawValue
        self.formattedValue = formattedValue
        titleLabel.text = title
        amountTextField.text = formattedValue ?? rawValue
        amountTextField.textColor = isEditable
            ? GiniColor(light: .GiniBank.dark1, dark: .GiniBank.light1).uiColor()
            : GiniColor(light: .GiniBank.dark6, dark: .GiniBank.light6).uiColor()
        amountTextField.isUserInteractionEnabled = isEditable
        amountTextField.accessibilityLabel = title
        amountTextField.accessibilityIdentifier = identifier
            ?? TransactionSummaryAccessibilityIdentifiers.amountField.rawValue
        amountTextField.accessibilityTraits = isEditable ? .none : .staticText
    }

    /** Re-renders the idle display after the view model re-parsed an edited value. */
    func update(formattedValue: String?) {
        self.formattedValue = formattedValue
        if !amountTextField.isEditing {
            amountTextField.text = formattedValue ?? rawValue
        }
    }

    @objc private func editingChanged() {
        rawValue = amountTextField.text ?? ""
        onValueChanged?(rawValue)
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        textField.text = rawValue
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        textField.text = formattedValue ?? rawValue
        UIAccessibility.post(notification: .layoutChanged, argument: textField)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private enum Constants {
        static let topPadding: CGFloat = 24
        static let bottomPadding: CGFloat = 16
        static let horizontalPadding: CGFloat = 20
        static let spacing: CGFloat = 4
        static let minimumFontSize: CGFloat = 20
        static let minimumTapTarget: CGFloat = 44
    }
}
