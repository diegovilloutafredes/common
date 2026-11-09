//
//  FormsViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - FormsViewController
final class FormsViewController: BaseViewModelableViewController<FormsViewModelProtocol> {

    private lazy var nameField = makeTextField(
        placeholder: "Full Name",
        contentType: .name,
        keyboardType: .default
    )
    .onEditingChanged { [weak self] field in
        guard let self else { return }
        viewModel.validate(field: .name, value: field.text)
    }
    .onReturnKeyPressed { [weak self] _ in
        guard let self else { return }
        emailField.becomeFirstResponder()
    }

    private lazy var emailField = makeTextField(
        placeholder: "Email Address",
        contentType: .emailAddress,
        keyboardType: .emailAddress
    )
    .onEditingChanged { [weak self] field in
        guard let self else { return }
        viewModel.validate(field: .email, value: field.text)
    }
    .onReturnKeyPressed { [weak self] _ in
        guard let self else { return }
        passwordField.becomeFirstResponder()
    }

    private lazy var passwordField = makeTextField(
        placeholder: "Password (min 6 chars)",
        contentType: .newPassword,
        keyboardType: .default
    )
    .isSecureTextEntry(true)
    .addToggleVisibilityButton()
    .onEditingChanged { [weak self] field in
        guard let self else { return }
        viewModel.validate(field: .password, value: field.text)
    }
    .onReturnKeyPressed { [weak self] _ in
        guard let self else { return }
        confirmPasswordField.becomeFirstResponder()
    }

    private lazy var confirmPasswordField = makeTextField(
        placeholder: "Confirm Password",
        contentType: .newPassword,
        keyboardType: .default
    )
    .isSecureTextEntry(true)
    .addToggleVisibilityButton()
    .onEditingChanged { [weak self] field in
        guard let self else { return }
        viewModel.validate(field: .confirmPassword, value: field.text)
    }
    .onReturnKeyPressed { [weak self] _ in
        guard let self else { return }
        view.endEditing(true)
    }

    private lazy var nameErrorLabel = makeErrorLabel()
    private lazy var emailErrorLabel = makeErrorLabel()
    private lazy var passwordErrorLabel = makeErrorLabel()
    private lazy var confirmPasswordErrorLabel = makeErrorLabel()
    private lazy var dniErrorLabel = makeErrorLabel()

    private lazy var dniField = DNITextField()
        .with { $0.accessibilityIdentifier = "dniField" }
        .borderWidth(1)
        .onEditingChanged { [weak self] field in
            guard let self else { return }
            viewModel.validate(field: .dni, value: field.text)
        }

    private lazy var submitButton = UIButton(
        configuration: .filled()
            .with {
                $0.attributedTitle = .init(
                    "Submit",
                    attributes: .init()
                        .with { $0.font = .appFont(style: .bold, size: 16) }
                )
                $0.baseBackgroundColor = .systemBlue
                $0.baseForegroundColor = .white
                $0.cornerStyle = .capsule
            }
    )
    .isEnabled(false)
    .onTap { [weak self] in guard let self else { return }; onSubmit() }
    .setConstraints { $0.set(height: 50) }

    @UIViewBuilder
    override var mainView: UIView {
        UIScrollView {
            VStack(
                margins: .init(top: 32, left: 24, bottom: 32, right: 24),
                spacing: 24
            ) {
                VStack(spacing: 16) {
                    VStack(spacing: 4) { nameField; nameErrorLabel }
                    VStack(spacing: 4) { emailField; emailErrorLabel }
                    VStack(spacing: 4) { passwordField; passwordErrorLabel }
                    VStack(spacing: 4) { confirmPasswordField; confirmPasswordErrorLabel }
                    VStack(spacing: 4) {
                        dniField
                        dniErrorLabel
                        UILabel()
                            .text("DNITextField: Chilean RUT entry with built-in formatting, validated by the .rut rule")
                            .font(.systemFont(ofSize: 11))
                            .textColor(.tertiaryLabel)
                            .numberOfLines(0)
                    }
                }

                submitButton

                VStack(
                    margins: .init(top: 12, left: 12, bottom: 12, right: 12),
                    spacing: 8
                ) {
                    HStack(alignment: .center, spacing: 6) {
                        UIImageView(image: .init(systemName: "info.circle.fill"))
                            .tintColor(.systemBlue)
                            .contentMode(.scaleAspectFit)
                            .setConstraints { $0.set(width: 18); $0.set(height: 18) }
                        UILabel()
                            .text("This module demonstrates:")
                            .font(.boldSystemFont(ofSize: 14))
                            .textColor(.label)
                    }
                    UILabel()
                        .text("• TextField chaining (.borderColor, .placeholder, .onEditingChanged)\n• Field validation via Common's FieldsValidator\n• Cross-field rule (Confirm Password .matches Password)\n• RUT rule on the DNI field (.rut)\n• Keyboard-aware layout (pinBottom to keyboardLayoutGuide)\n• Secure text entry with visibility toggle\n• Return key navigation between fields")
                        .font(.systemFont(ofSize: 13))
                        .textColor(.secondaryLabel)
                        .numberOfLines(0)
                }
                .backgroundColor(.secondarySystemBackground)
                .round(radius: 12)
            }
            .setConstraints {
                $0.snap(to: $1)
                $0.setWidth(to: $1.widthAnchor)
            }
        }
        .setConstraints {
            $0.snapLeadTopTrail(to: $1.safeAreaLayoutGuide)
            $0.pinBottom(to: $1.keyboardLayoutGuide.topAnchor)
        }
    }

    /// The hook sets the borders through `cgColor`, which doesn't follow a dark-mode switch by itself: declaring the
    /// style re-runs it on iOS 17 and 18 too.
    override class var contentUpdateTraits: [UITrait] { [UITraitUserInterfaceStyle.self] }

    override func setupView() {
        super.setupView()
        set(title: viewModel.title)
        view.backgroundColor(.systemBackground)
        setupAsKeyboardDismissable()
    }

    /// Acts on each `viewModel.event` once, however many times the hook re-runs.
    private var eventCursor = ViewEventCursor()

    /// Renders the validator's observable state: submit gating plus one error label and
    /// border per field. Re-runs after every `validate(field:value:)` and `submit`, and on a
    /// dark-mode switch. It renders every state, before the first keystroke (`nil`) included,
    /// so the borders take the new style whenever it re-runs.
    override func updateContent() {
        super.updateContent()
        if let event = eventCursor.take(viewModel.event) {
            switch event {
            case .submitted(let message): Snackbar.show(.init(message: message))
            }
        }
        let state = viewModel.validation
        submitButton.isEnabled(state?.isValid ?? false)
        for field in [FormsViewModel.Field.name, .email, .password, .confirmPassword, .dni] {
            let message = state?.fields[field]?.message
            errorLabel(for: field).text(message).isHidden(message.isNil)
            textField(for: field).borderColor(message.isNil ? .systemGray3 : .systemRed)
        }
    }

    private func onSubmit() {
        view.endEditing(true)
        viewModel.submit()
    }
}

// MARK: - Factory
extension FormsViewController {
    private func makeTextField(
        placeholder: String,
        contentType: UITextContentType,
        keyboardType: UIKeyboardType
    ) -> UITextField {
        UITextField()
            .borderWidth(1)
            .font(.systemFont(ofSize: 16))
            .textColor(.label)
            .placeholder(placeholder, color: .systemGray2, font: .systemFont(ofSize: 16))
            .contentType(contentType)
            .keyboardType(keyboardType)
            .setAsRoundedView(radius: 8)
            .setConstraints { $0.set(height: 50) }
            .leftView(UIView(frame: .init(x: .zero, y: .zero, width: 12, height: .zero)))
    }

    private func makeErrorLabel() -> UILabel {
        UILabel()
            .font(.systemFont(ofSize: 12))
            .textColor(.systemRed)
            .numberOfLines()
            .isHidden(true)
    }
}

// MARK: - Private
private extension FormsViewController {
    func errorLabel(for field: FormsViewModel.Field) -> UILabel {
        switch field {
        case .name: nameErrorLabel
        case .email: emailErrorLabel
        case .password: passwordErrorLabel
        case .confirmPassword: confirmPasswordErrorLabel
        case .dni: dniErrorLabel
        }
    }

    func textField(for field: FormsViewModel.Field) -> UITextField {
        switch field {
        case .name: nameField
        case .email: emailField
        case .password: passwordField
        case .confirmPassword: confirmPasswordField
        case .dni: dniField
        }
    }
}
