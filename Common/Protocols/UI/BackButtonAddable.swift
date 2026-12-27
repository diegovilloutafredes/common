//
//  BackButtonAddable.swift
//

import UIKit

// MARK: - BackButtonAddable
/// A protocol for view controllers that support adding a custom back button to the navigation bar.
public protocol BackButtonAddable: UIViewController {
    
    /// Adds a back button with the specified icon and handler.
    /// - Parameters:
    ///   - icon: The image to use for the back button.
    ///   - handler: A closure to be called when the back button is pressed.
    func addBackButton(_ icon: UIImage?, handler: CompletionHandler)
}

// MARK: - where Self: UIViewController
extension BackButtonAddable {
    public func addBackButton(_ icon: UIImage? = BackButtonAddableDefaultValues.icon, handler: CompletionHandler) { addBackButton(icon) { handler?() } }
}

nonisolated(unsafe) private var backButtonPressedHandlerKey: UInt8 = 0

extension UIViewController {
    public enum BackButtonAddableDefaultValues {
        /// The left arrow, drawn mirrored in a right-to-left layout. Not `arrow.backward`, which mirrors by itself:
        /// on iOS 18 a bar button with that symbol reads its raw name to assistive technologies.
        public static var icon: UIImage? { .symbol("arrow.left")?.imageFlippedForRightToLeftLayoutDirection() }
    }

    private var onBackButtonPressedHandler: Action? {
        get { objc_getAssociatedObject(self, &backButtonPressedHandlerKey) as? Action }
        set { objc_setAssociatedObject(self, &backButtonPressedHandlerKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    @discardableResult public func addBackButton(_ icon: UIImage? = BackButtonAddableDefaultValues.icon, action: @escaping Action) -> Self {
        with {
            $0.onBackButtonPressedHandler = action
            let leftBarButtonItem = UIBarButtonItem(
                image: icon,
                style: .plain,
                target: $0,
                action: #selector(onBackButtonPressed)
            )
            $0.navigationItem.setLeftBarButton(leftBarButtonItem, animated: false)
        }
    }

    @objc private func onBackButtonPressed() { onBackButtonPressedHandler?() }
}
