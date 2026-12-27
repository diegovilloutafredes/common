//
//  SnackbarView.swift
//

import UIKit

// MARK: - SnackbarViewModel
protocol SnackbarViewModel: ViewModel {
    var background: UIColor { get }
    var message: String { get }
    var messageFont: UIFont { get }
    var duration: TimeInterval { get }
    var actionTitle: String? { get }
    var actionFont: UIFont { get }
    var onAction: CompletionHandler { get }
    var onDismiss: CompletionHandler { get }
}

// MARK: - Default implementation
extension SnackbarViewModel {
    var background: UIColor { .darkGray.withAlphaComponent(0.95) }
}

// MARK: - SnackbarView

/// A view that displays the snackbar content.
final class SnackbarView: BaseViewModelableView<SnackbarViewModel> {
    private lazy var card = HStack(
        alignment: .center,
        distribution: .equalSpacing,
        margins: .init(top: 16, left: 16, bottom: 16, right: 16),
        spacing: 8
    ) {
        UILabel(viewModel.message)
            .adjustsFontSizeToFitWidth()
            .textColor(.white)
            .font(viewModel.messageFont)
            .numberOfLines(3)

        if viewModel.actionTitle.isNotNil {
            UIButton(type: .system)
                .adjustsFontSizeToFitWidth()
                .font(viewModel.actionFont)
                .title(viewModel.actionTitle)
                .titleColor(.white)
                .onTap { [weak self] in guard let self, !isDismissing else { return }
                    viewModel.onAction?()
                    dismiss()
                }
        }
    }
    .backgroundColor(viewModel.background)
    .setAsRoundedView(radius: 4)
    .setConstraints { $0.snap(to: $1, insets: .init(top: .zero, left: 16, bottom: .zero, right: 16)) }

    @UIViewBuilder override var mainView: UIView {
        UIView { card }
    }

    /// The full-width container exists only to position the card — touches on
    /// the transparent strips beside it must reach the UI beneath the snackbar.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        card.point(inside: convert(point, to: card), with: event)
    }

    // MARK: - Setup
    override func setupView() {
        super.setupView()
        guard let hostWindow else { return }
        hostWindow.addSubview(keyboardTracker)
        // The keyboard guide's top is the safe-area bottom while no keyboard is shown.
        setConstraints { [keyboardTracker] snackbar, window in
            snackbar.snapLeadTrail(to: window.safeAreaLayoutGuide)
            snackbar.pinBottom(to: keyboardTracker.keyboardLayoutGuide.topAnchor)
        }
        hostWindow.addSubview(self)
    }

    /// A transparent, non-interactive view covering the host window, whose keyboard layout guide places the snackbar.
    /// UIKit doesn't maintain a window's own keyboard layout guide (its frame stays zero), only those of the views
    /// inside the window. Removed together with the snackbar.
    private lazy var keyboardTracker = UIView()
        .isUserInteractionEnabled(false)
        .setConstraints { $0.snap(to: $1) }

    private var timer: Timer?

    /// Set when dismissal starts, so the action button, the timer and a replacing snackbar dismiss it only once.
    private var isDismissing = false

    private var hostWindow: UIWindow? { Snackbar.hostWindow() }

    private var translationDistance: CGFloat { (hostWindow?.safeAreaInsets.bottom ?? .zero) + bounds.height + 32 }
}

extension SnackbarView {
    func present() {
        guard hostWindow.isNotNil else {
            // No host window — the snackbar cannot show, but the caller still
            // gets its dismissal callback. dismiss()'s nil-window branch
            // delivers it without animating.
            return dismiss()
        }

        // The slide-in lays out the whole host window, which must not happen inside the caller's pass: a snackbar shown
        // from a controller's updateContent() would lay that controller out again from inside its own pass. Hidden until
        // then, so the commit at the end of this turn can't show it at rest before the transform moves it down.
        isHidden(true)
        Task { @MainActor [weak self] in self?.slideIn() }
    }

    /// Lays the snackbar out, slides it in and starts its auto-dismiss timer, unless its dismissal already began.
    private func slideIn() {
        guard !isDismissing, let hostWindow else { return }

        hostWindow.layoutIfNeeded()

        transform(.init(translationX: .zero, y: translationDistance))
        isHidden(false)
        AccessibilityAnnouncement.post(viewModel.message)

        UIView.animate(
            withDuration: .DefaultValues.animationDuration,
            delay: .zero,
            usingSpringWithDamping: 0.7,
            initialSpringVelocity: 0.5,
            options: .curveEaseInOut
        ) { [weak self] in guard let self else { return }; transform(.identity) }

        // Registered in .common (not the default mode a scheduled timer gets)
        // so auto-dismiss keeps counting while the user scrolls underneath.
        let timer = Timer(
            timeInterval: viewModel.duration,
            repeats: false
        ) { [weak self] _ in guard let self else { return }; dismiss() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func dismiss() {
        guard !isDismissing else { return }
        isDismissing = true
        timer?.invalidate()

        guard hostWindow.isNotNil else {
            removeFromSuperview()
            keyboardTracker.removeFromSuperview()
            viewModel.onDismiss?()
            return
        }

        UIView.animate(
            withDuration: .DefaultValues.animationDuration,
            delay: .zero,
            options: .curveEaseInOut,
            animations: { [weak self] in guard let self else { return }; transform(.init(translationX: .zero, y: translationDistance)) }
        ) { [weak self] _ in guard let self else { return }
            removeFromSuperview()
            keyboardTracker.removeFromSuperview()
            viewModel.onDismiss?()
        }
    }
}
