//
//  AlertsViewController.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - AlertsViewController
/// Buttons whose only job is to show an alert, a snackbar or a toast present it from their handlers. The view model
/// fires an event only for a decision it makes: the simulated save that fails.
final class AlertsViewController: BaseViewModelableViewController<AlertsViewModelProtocol> {
    /// The custom alerts the buttons below show; nothing outside this screen picks one.
    private enum CustomAlertStyle {
        case basic
        case withCancel
        case noDismissOnBackground
        case customContent
    }

    // MARK: - Inline Feedback
    private lazy var snackbarButton = makeButton(title: "Show Snackbar", color: .systemBlue) {
        Snackbar.show(.init(message: "This is a Snackbar notification"))
    }

    private lazy var toastButton = makeButton(title: "Show Toast", color: .systemGreen) {
        Toast.present(with: "This is a Toast message", duration: .medium)
    }

    private lazy var actionSnackbarButton = makeButton(title: "Snackbar with Action", color: .systemCyan) {
        Snackbar.show(.init(
            message: "Message archived",
            actionTitle: "Undo",
            onAction: { Toast.present(with: "Undone ✓", duration: .short) },
            onDismiss: { Logger.log("Snackbar dismissed") }
        ))
    }

    // MARK: - Events from the view model
    private lazy var saveButton = makeButton(title: "Save (fails after 3 s)", color: .systemBlue) { [weak self] in
        guard let self else { return }
        viewModel.save()
    }

    private lazy var detentsSheetButton = makeButton(title: "Sheet with Detents", color: .systemMint) { [weak self] in
        guard let self else { return }
        presentDetentsSheet()
    }

    private lazy var activityButton = makeButton(title: "Activity Indicator (2s)", color: .systemPurple) { [weak self] in
        guard let self else { return }
        startActivityIndicator()
        Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: .seconds(2))
            stopActivityIndicator()
        }
    }

    // MARK: - System Dialogs
    private lazy var alertButton = makeButton(title: "Show System Alert", color: .systemOrange) { [weak self] in
        guard let self else { return }
        presentAlertView(
            type: .customAlert(title: "Alert", message: "This is a system alert dialog."),
            acceptAction: nil,
            cancelAction: nil
        )
    }

    private lazy var alertWithActionsButton = makeButton(title: "Alert with Actions", color: .systemRed) { [weak self] in
        guard let self else { return }
        presentAlertView(
            type: .customAlert(title: "Confirm", message: "Do you want to proceed with this action?"),
            acceptTitle: "Proceed",
            cancelTitle: "Not Now",
            acceptAction: { _ in
                Snackbar.show(.init(message: "Action accepted"))
            },
            cancelAction: { _ in
                Toast.present(with: "Action cancelled", duration: .short)
            }
        )
    }

    // MARK: - Custom Modal Alerts
    private lazy var basicCustomAlertButton = makeButton(title: "Basic Alert (icon + confirm)", color: .systemIndigo) { [weak self] in
        guard let self else { return }
        showCustomAlert(style: .basic)
    }

    private lazy var cancelCustomAlertButton = makeButton(title: "Alert with Cancel Button", color: .systemPink) { [weak self] in
        guard let self else { return }
        showCustomAlert(style: .withCancel)
    }

    private lazy var mandatoryCustomAlertButton = makeButton(title: "Mandatory (no background tap)", color: .brown) { [weak self] in
        guard let self else { return }
        showCustomAlert(style: .noDismissOnBackground)
    }

    private lazy var customContentAlertButton = makeButton(title: "Custom Content View", color: .systemTeal) { [weak self] in
        guard let self else { return }
        showCustomAlert(style: .customContent)
    }

    @UIViewBuilder
    override var mainView: UIView {
        UIScrollView {
            VStack(
                margins: .init(top: 24, left: 16, bottom: 32, right: 16),
                spacing: 20
            ) {
                sectionCard(
                    title: "Inline Feedback",
                    icon: "bubble.left.fill",
                    description: "Non-blocking notifications that appear briefly and dismiss automatically. Use for confirmations and status updates."
                ) {
                    VStack(spacing: 10) {
                        snackbarButton
                        actionSnackbarButton
                        toastButton
                        activityButton
                    }
                }
                sectionCard(
                    title: "Events from the View Model",
                    icon: "exclamationmark.icloud.fill",
                    description: "Save asks the view model, which decides about 3 s later that the save failed and fires a ViewEvent; the controller presents the alert from updateContent(). Open the sheet before then: the controller takes the event only when it presents nothing (take(_:ifAble:)), so the alert waits until you swipe the sheet down."
                ) {
                    VStack(spacing: 10) {
                        saveButton
                        detentsSheetButton
                    }
                }
                sectionCard(
                    title: "System Dialogs",
                    icon: "exclamationmark.triangle.fill",
                    description: "Native UIAlertController dialogs. Blocking, modal, with optional accept and cancel actions."
                ) {
                    VStack(spacing: 10) {
                        alertButton
                        alertWithActionsButton
                    }
                }
                sectionCard(
                    title: "Custom Modal Alerts",
                    icon: "rectangle.center.inset.filled",
                    description: "CustomAlertViewController accepts any UIView as content, from the standard AlertView to fully bespoke layouts. These buttons only show an alert, so each presents it from its own handler."
                ) {
                    VStack(spacing: 10) {
                        basicCustomAlertButton
                        cancelCustomAlertButton
                        mandatoryCustomAlertButton
                        customContentAlertButton
                    }
                }
            }.setConstraints {
                $0.snap(to: $1)
                $0.setWidth(to: $1.widthAnchor)
            }
        }.setConstraints { $0.snap(to: $1) }
    }

    override func setupView() {
        super.setupView()
        set(title: viewModel.title)
        view.backgroundColor(.systemBackground)
    }

    /// Acts on each `viewModel.event` once, however many times the hook re-runs.
    private var eventCursor = ViewEventCursor()

    /// Under the detents sheet the controller can't present, so the event stays pending until the sheet is gone:
    /// `presentedViewController` isn't observed, and the sheet's dismissal schedules the pass that takes it.
    override func updateContent() {
        super.updateContent()
        let isSaving = viewModel.isSaving
        saveButton.configuration?.title = isSaving ? "Saving…" : "Save (fails after 3 s)"
        saveButton.isEnabled(!isSaving)
        if let event = eventCursor.take(viewModel.event, ifAble: presentedViewController.isNil) {
            switch event {
            case .saveFailed(let message): presentSaveFailure(message: message)
            }
        }
    }

    private func sectionCard(
        title: String,
        icon: String,
        description: String,
        @UIViewBuilder content: () -> UIView
    ) -> UIView {
        VStack(
            margins: .init(top: 16, left: 16, bottom: 16, right: 16),
            spacing: 12
        ) {
            HStack(alignment: .center, spacing: 8) {
                UIImageView(image: .init(systemName: icon))
                    .tintColor(.label)
                    .contentMode(.scaleAspectFit)
                    .setConstraints { $0.set(width: 20); $0.set(height: 20) }
                UILabel().text(title).font(.boldSystemFont(ofSize: 18)).textColor(.label)
            }
            UILabel().text(description).font(.systemFont(ofSize: 13)).textColor(.secondaryLabel).numberOfLines(0)
            content()
        }
        .backgroundColor(.secondarySystemBackground)
        .round(radius: 12)
    }

    private func makeButton(title: String, color: UIColor, action: @escaping Action) -> UIButton {
        UIButton(
            configuration: .filled()
                .title(title)
                .baseBackgroundColor(color)
                .cornerStyle(.capsule)
        )
        .onTap(action)
        .setConstraints { $0.set(height: 46) }
    }
}

// MARK: - Sheet with detents
extension AlertsViewController: UIAdaptivePresentationControllerDelegate {
    /// A swipe-down reaches the delegate, not a `dismiss` completion: the pass it schedules presents a failure that
    /// arrived while the sheet was up.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        setNeedsContentUpdate()
    }

    private func presentDetentsSheet() {
        let sheet = DetentsSheetViewController()
        sheet.sheetPresentationController?.detents([.medium(), .large()])
        sheet.presentationController?.delegate = self
        present(sheet, animated: true)
    }
}

// MARK: - Custom alerts
private extension AlertsViewController {
    func presentSaveFailure(message: String) {
        presentCustomAlert(
            AlertView(viewModel: AlertViewModelPayload(
                icon: UIImage(systemName: "exclamationmark.icloud.fill"),
                title: "Save Failed",
                attributedMessage: NSAttributedString(string: message),
                actionButtonTitle: "OK",
                onActionButtonPressedHandler: { [weak self] in guard let self else { return }; dismiss(animated: true) }
            )),
            onBackgroundTap: { [weak self] in guard let self else { return }; dismiss(animated: true) }
        )
    }

    private func showCustomAlert(style: CustomAlertStyle) {
        switch style {
        case .basic:
            presentCustomAlert(
                AlertView(viewModel: AlertViewModelPayload(
                    icon: UIImage(systemName: "bell.fill"),
                    title: "Notification",
                    attributedMessage: NSAttributedString(string: "This uses AlertView with an icon and a single confirm button. Tap the background or press Got it to dismiss."),
                    actionButtonTitle: "Got it",
                    onActionButtonPressedHandler: { [weak self] in guard let self else { return }; dismiss(animated: true) }
                )),
                onBackgroundTap: { [weak self] in guard let self else { return }; dismiss(animated: true) }
            )

        case .withCancel:
            presentCustomAlert(
                AlertView(viewModel: AlertViewModelPayload(
                    icon: UIImage(systemName: "trash.fill"),
                    title: "Delete Item?",
                    attributedMessage: NSAttributedString(string: "This action cannot be undone. The item will be permanently removed."),
                    actionButtonTitle: "Delete",
                    cancelButtonTitle: "Cancel",
                    onActionButtonPressedHandler: { [weak self] in
                        guard let self else { return }
                        dismiss(animated: true)
                        Snackbar.show(.init(message: "Item deleted"))
                    },
                    onCancelButtonPressedHandler: { [weak self] in guard let self else { return }; dismiss(animated: true) }
                )),
                onBackgroundTap: { [weak self] in guard let self else { return }; dismiss(animated: true) }
            )

        case .noDismissOnBackground:
            presentCustomAlert(
                AlertView(viewModel: AlertViewModelPayload(
                    title: "Mandatory Action",
                    attributedMessage: NSAttributedString(string: "Tapping outside this alert does nothing. You must press the button below to dismiss."),
                    actionButtonTitle: "I Understand",
                    onActionButtonPressedHandler: { [weak self] in guard let self else { return }; dismiss(animated: true) },
                    shouldHandleBackgroundClick: false
                )),
                onBackgroundTap: nil
            )

        case .customContent:
            presentCustomAlert(makeSuccessCard(), onBackgroundTap: { [weak self] in guard let self else { return }; dismiss(animated: true) })
        }
    }

    func presentCustomAlert(_ content: UIView, onBackgroundTap handler: CompletionHandler) {
        let vc = CustomAlertWireframe.createModule(content, onDismissRequested: handler)
        present(vc, animated: true)
    }

    func makeSuccessCard() -> UIView {
        VStack(
            margins: .init(top: 32, left: 24, bottom: 28, right: 24),
            spacing: 16
        ) {
            VStack(alignment: .center) {
                UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
                    .tintColor(.systemGreen)
                    .contentMode(.scaleAspectFit)
                    .setConstraints { $0.set(width: 64); $0.set(height: 64) }
            }
            UILabel()
                .text("Payment Sent!")
                .font(.boldSystemFont(ofSize: 22))
                .textAlignment(.center)
                .textColor(.label)
            UILabel()
                .text("Your transfer of $150.00 was processed successfully.")
                .font(.systemFont(ofSize: 15))
                .textAlignment(.center)
                .textColor(.secondaryLabel)
                .numberOfLines(0)
            UIButton(configuration: .filled()
                .title("Done")
                .baseBackgroundColor(.systemGreen)
                .cornerStyle(.capsule)
            )
            .onTap { [weak self] in guard let self else { return }; dismiss(animated: true) }
            .setConstraints { $0.set(height: 46) }
        }
        .backgroundColor(.systemBackground)
    }
}
