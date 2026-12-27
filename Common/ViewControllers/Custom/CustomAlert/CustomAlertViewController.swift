//
//  CustomAlertViewController.swift
//

import UIKit

// MARK: - CustomAlertViewController

/// A custom alert view controller that presents a content view with a dimming background.
public final class CustomAlertViewController: BaseViewController {
    private let backgroundColor: UIColor
    private let contentView: UIView
    private var onDismissRequestedHandler: CompletionHandler

    /// Initializes a new custom alert.
    /// - Parameters:
    ///   - backgroundColor: The background color of the dimming view. Defaults to black with 0.5 alpha.
    ///   - contentView: The view to display as the alert content.
    ///   - handler: A closure to execute when dismissal is requested (e.g., tapping the background).
    public init(backgroundColor: UIColor = .black.withAlphaComponent(0.5), contentView: UIView, onDismissRequested handler: CompletionHandler = nil) {
        self.backgroundColor = backgroundColor
        self.contentView = contentView
        self.onDismissRequestedHandler = handler
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("NSCoder is not supported")
    }

    @UIViewBuilder public override var mainView: UIView {
        EscapableView {
            UIButton()
                .backgroundColor(backgroundColor)
                .onTap { [weak self] in self?.onDismissRequestedHandler?() }
                // Without a handler a tap does nothing, so assistive technologies skip the backdrop.
                .with { $0.isAccessibilityElement = onDismissRequestedHandler.isNotNil }
                .setConstraints { $0.snap(to: $1) }
            contentView
                .cornerRadius(.DefaultValues.AlertView.cornerRadius)
                .setConstraints {
                    $0.alignCenterY(with: $1)
                    $0.snapLeadTrail(to: $1, insets: .init(top: .zero, left: 32, bottom: .zero, right: 32))
                }
        }
        .with { $0.onEscape = { [weak self] in self?.requestDismissal() ?? false } }
        .setConstraints { $0.snap(to: $1) }
    }

    public override func setupView() {
        backgroundColor(.clear)
        // Assistive technologies reach the alert only, not the screen behind it.
        view.accessibilityViewIsModal = true
    }

    /// Asks for the dismissal through the handler, and says whether there was one to ask.
    private func requestDismissal() -> Bool {
        guard let onDismissRequestedHandler else { return false }
        onDismissRequestedHandler()
        return true
    }
}

// MARK: - EscapableView
/// The view that holds the alert, and answers the escape gesture of an assistive technology for everything in it.
private final class EscapableView: UIView {
    var onEscape: (() -> Bool)?

    override func accessibilityPerformEscape() -> Bool { onEscape?() ?? false }
}
