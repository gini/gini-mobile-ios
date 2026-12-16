//
//  ExtractionResultCell.swift
//
//  Copyright © 2026 Gini GmbH. All rights reserved.
//

import UIKit
import GiniCaptureSDK
import GiniBankSDK

/**
 Labelled field row of the "Review transfer" screen: a small caption above a rounded,
 card-like text field. Used in both the SEPA and cross-border flows. Pass `isEditable: false`
 to render the value read-only and dimmed.
 */
final class ExtractionResultCell: UITableViewCell, CodeLoadableView {

    // MARK: - Subviews

    private(set) lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = GiniColor(light: .GiniBank.dark6, dark: .GiniBank.light6).uiColor()
        label.numberOfLines = 0
        label.isAccessibilityElement = false
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private lazy var fieldContainerView: UIView = {
        let view = UIView()
        view.backgroundColor = GiniColor(light: .GiniBank.light1, dark: .GiniBank.dark3).uiColor()
        view.layer.cornerRadius = Constants.cornerRadius
        view.layer.masksToBounds = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private(set) lazy var valueTextField: UITextField = {
        let field = UITextField()
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.borderStyle = .none
        field.translatesAutoresizingMaskIntoConstraints = false
        return field
    }()

    // MARK: - Init

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    // MARK: - Configuration

    /**
     - Parameters:
       - title: Caption shown above the field.
       - value: Current extraction value.
       - identifier: Raw extraction name, exposed as the field's accessibility identifier for UI tests.
       - isEditable: Whether the user may change the value. Read-only values keep full contrast and are
         announced normally; editing is blocked by the text field delegate.
       - returnKeyType: Return key shown while editing.
     */
    func configure(title: String,
                   value: String?,
                   identifier: String?,
                   isEditable: Bool,
                   returnKeyType: UIReturnKeyType = .done) {
        titleLabel.text = title
        valueTextField.text = value
        valueTextField.isUserInteractionEnabled = isEditable
        valueTextField.returnKeyType = returnKeyType
        valueTextField.textColor = isEditable
            ? GiniColor(light: .GiniBank.dark1, dark: .GiniBank.light1).uiColor()
            : GiniColor(light: .GiniBank.dark6, dark: .GiniBank.light6).uiColor()
        valueTextField.accessibilityLabel = title
        valueTextField.accessibilityIdentifier = identifier
        valueTextField.accessibilityTraits = isEditable ? .none : .staticText
    }

    // MARK: - Layout

    private func setupView() {
        selectionStyle = .none
        backgroundColor = .clear

        contentView.addSubview(titleLabel)
        contentView.addSubview(fieldContainerView)
        fieldContainerView.addSubview(valueTextField)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                                constant: Constants.horizontalPadding),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor,
                                                 constant: -Constants.horizontalPadding),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor,
                                            constant: Constants.verticalPadding),

            fieldContainerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                                        constant: Constants.horizontalPadding),
            fieldContainerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor,
                                                         constant: -Constants.horizontalPadding),
            fieldContainerView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor,
                                                    constant: Constants.labelToFieldSpacing),
            fieldContainerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor,
                                                       constant: -Constants.verticalPadding),
            fieldContainerView.heightAnchor.constraint(greaterThanOrEqualToConstant: Constants.fieldMinimumHeight),

            valueTextField.leadingAnchor.constraint(equalTo: fieldContainerView.leadingAnchor,
                                                    constant: Constants.fieldPadding),
            valueTextField.trailingAnchor.constraint(equalTo: fieldContainerView.trailingAnchor,
                                                     constant: -Constants.fieldPadding),
            valueTextField.topAnchor.constraint(equalTo: fieldContainerView.topAnchor,
                                                constant: Constants.fieldVerticalPadding),
            valueTextField.bottomAnchor.constraint(equalTo: fieldContainerView.bottomAnchor,
                                                   constant: -Constants.fieldVerticalPadding)
        ])
    }
}

// MARK: - Constants

private extension ExtractionResultCell {
    enum Constants {
        static let cornerRadius: CGFloat = 14
        static let horizontalPadding: CGFloat = 20
        static let verticalPadding: CGFloat = 8
        static let labelToFieldSpacing: CGFloat = 6
        static let fieldPadding: CGFloat = 14
        static let fieldVerticalPadding: CGFloat = 12
        static let fieldMinimumHeight: CGFloat = 50
    }
}
