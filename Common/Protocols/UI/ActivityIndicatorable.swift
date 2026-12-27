//
//  ActivityIndicatorable.swift
//

import UIKit

nonisolated(unsafe) private var stashedRightViewKey: UInt8 = 0
nonisolated(unsafe) private var stashedRightViewModeKey: UInt8 = 0
nonisolated(unsafe) private var preHiddenSubviewsKey: UInt8 = 0

// MARK: - ActivityIndicatorable
/// A protocol for objects that can manage the visibility and state of an activity indicator.
@MainActor
public protocol ActivityIndicatorable: AnyObject {
    
    /// Starts the activity indicator with the default color.
    func startActivityIndicator()
    
    /// Starts the activity indicator with a specific color.
    /// - Parameter color: The color to apply to the activity indicator.
    func startActivityIndicator(with color: UIColor)
    
    /// Stops the activity indicator.
    func stopActivityIndicator()
}

// MARK: - where Self: BaseCoordinator
extension ActivityIndicatorable where Self: BaseCoordinator {
    private var activityIndicatorable: ActivityIndicatorable? { navigationController.topViewController }
    public func startActivityIndicator() { activityIndicatorable?.startActivityIndicator() }
    public func startActivityIndicator(with color: UIColor) { activityIndicatorable?.startActivityIndicator(with: color) }
    public func stopActivityIndicator() { activityIndicatorable?.stopActivityIndicator() }
}

// MARK: - where Self: UITextField
extension ActivityIndicatorable where Self: UITextField {
    public func startActivityIndicator() { startActivityIndicator(with: textColor ?? UIColor.indicatorColor(over: backgroundColor) ?? .label) }

    public func startActivityIndicator(with color: UIColor) {
        let activityIndicator = UIActivityIndicatorView()
            .color(color)
            .animate()
            .with { $0.sizeToFit() }

        // Stash the current rightView/rightViewMode so stop can restore them.
        // On a double-start the spinner is already installed — keep the original stash.
        if !(rightView is UIActivityIndicatorView) {
            objc_setAssociatedObject(self, &stashedRightViewKey, rightView, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            objc_setAssociatedObject(self, &stashedRightViewModeKey, rightViewMode.rawValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }

        rightView(activityIndicator)
    }

    public func stopActivityIndicator() {
        guard let activityIndicator = rightView as? UIActivityIndicatorView else { return }
        activityIndicator.stopAnimating()

        rightView = objc_getAssociatedObject(self, &stashedRightViewKey) as? UIView
        if
            let rawMode = objc_getAssociatedObject(self, &stashedRightViewModeKey) as? Int,
            let mode = UITextField.ViewMode(rawValue: rawMode) {
            rightViewMode = mode
        }

        objc_setAssociatedObject(self, &stashedRightViewKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        objc_setAssociatedObject(self, &stashedRightViewModeKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

// MARK: - where Self: UIView
extension ActivityIndicatorable where Self: UIView {
    public func startActivityIndicator() {
        dispatchOnMain { [weak self] in guard let self else { return }; startActivityIndicator(with: UIColor.indicatorColor(over: backgroundColor) ?? .label) }
    }

    public func startActivityIndicator(with color: UIColor) {
        let activityIndicator = UIActivityIndicatorView()
            .color(color)
            .with { $0.sizeToFit() }
            .setConstraints { $0.alignCenter(with: $1) }

        defer { activityIndicator.startAnimating() }

        // Record which subviews were already hidden so stop restores exactly that
        // state. On a double-start the record already exists — keep the original.
        if objc_getAssociatedObject(self, &preHiddenSubviewsKey).isNil {
            let preHidden = NSHashTable<UIView>.weakObjects()
            subviews
                .filter { $0.isHidden && !($0 is UIActivityIndicatorView) }
                .forEach { preHidden.add($0) }
            objc_setAssociatedObject(self, &preHiddenSubviewsKey, preHidden, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }

        // isHidden, not hide(animated:): the subviews' alpha must survive the round-trip.
        subviews
            .forEach {
                ($0 as? UIActivityIndicatorView)?.removeFromSuperview()
                $0.isHidden = true
            }

        subviews { activityIndicator }
    }

    public func stopActivityIndicator() {
        dispatchOnMain { [weak self] in guard let self else { return }
            let preHidden = objc_getAssociatedObject(self, &preHiddenSubviewsKey) as? NSHashTable<UIView>

            // Never started: nothing to restore, don't disturb subview state.
            guard preHidden.isNotNil || subviews.contains(where: { $0 is UIActivityIndicatorView })
            else { return }

            subviews
                .filter { !(preHidden?.contains($0) ?? false) }
                .forEach { $0.isHidden = false }

            subviews
                .compactMap { $0 as? UIActivityIndicatorView }
                .forEach {
                    $0.stopAnimating()
                    $0.removeFromSuperview()
                }

            objc_setAssociatedObject(self, &preHiddenSubviewsKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
}

// MARK: - where Self: UIViewController
extension ActivityIndicatorable where Self: UIViewController {
    public func startActivityIndicator() {
        dispatchOnMain { [weak self] in guard let self else { return }
            var color: UIColor {
                UIColor.indicatorColor(over: navigationController?.navigationBar.backgroundColor) ??
                navigationController?.navigationBar.titleColor ??
                .label
            }

            startActivityIndicator(with: color)
        }
    }

    public func startActivityIndicator(with color: UIColor) {
        let activityIndicator = UIActivityIndicatorView()
            .color(color)
            .with { $0.sizeToFit() }

        defer { activityIndicator.startAnimating() }

        guard
            let nc = navigationController,
            !nc.isNavigationBarHidden
        else {
            view
                .subviews
                .compactMap { $0 as? UIActivityIndicatorView }
                .forEach { $0.removeFromSuperview() }

            view.subviews { activityIndicator.setConstraints { $0.alignCenter(with: $1) } }

            return
        }

        let activityIndicatorAsBarButtonItem = UIBarButtonItem(customView: activityIndicator)

        guard
            navigationItem.rightBarButtonItems?.isEmpty ?? true
        else {
            var itemsToAdd = navigationItem
                .rightBarButtonItems?
                .filter { !($0.customView is UIActivityIndicatorView) }

            itemsToAdd?.append(activityIndicatorAsBarButtonItem)
            navigationItem.setRightBarButtonItems(itemsToAdd, animated: true)
            return
        }

        navigationItem.setRightBarButton(activityIndicatorAsBarButtonItem, animated: true)
    }

    public func stopActivityIndicator() {
        dispatchOnMain { [weak self] in guard let self else { return }
            guard
                let nc = navigationController,
                !nc.isNavigationBarHidden
            else {
                view
                    .subviews
                    .compactMap { $0 as? UIActivityIndicatorView }
                    .forEach {
                        $0.stopAnimating()
                        $0.removeFromSuperview()
                    }
                return
            }

            navigationItem
                .rightBarButtonItems?
                .compactMap { $0.customView as? UIActivityIndicatorView }
                .forEach { $0.stopAnimating() }

            let itemsToAdd = navigationItem.rightBarButtonItems?.filter { !($0.customView is UIActivityIndicatorView) }
            navigationItem.setRightBarButtonItems(itemsToAdd, animated: true)
        }
    }
}

// MARK: - Default indicator color
private extension UIColor {
    /// The default indicator color over `background`: black or white, whichever contrasts more with it, when the
    /// background is mostly opaque. Otherwise `nil`, and the caller falls back (ultimately to `.label`, which follows
    /// the appearance).
    // shortcut: below 0.5 alpha what shows through depends on the content behind the view, which it can't see, so the
    // caller falls back to .label; an exact answer would composite the background over the content behind it. The
    // background is also read once, when the indicator starts: a dynamic background that changes appearance later
    // keeps the color chosen here, and following it takes a dynamic color that reads the background per appearance.
    static func indicatorColor(over background: UIColor?) -> UIColor? {
        guard let background, background.cgColor.alpha >= 0.5 else { return nil }
        // Black and white contrast equally (about 4.6:1) with a background of this relative luminance.
        return background.relativeLuminance > 0.179 ? .black : .white
    }

    /// The relative luminance the contrast ratio is defined on, from 0 (black) to 1 (white), ignoring the alpha.
    var relativeLuminance: CGFloat {
        var red: CGFloat = .zero, green: CGFloat = .zero, blue: CGFloat = .zero
        getRed(&red, green: &green, blue: &blue, alpha: nil)
        func linear(_ channel: CGFloat) -> CGFloat { channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

// MARK: - State-driven toggle (where Self: UIViewController)
extension ActivityIndicatorable where Self: UIViewController {

    /// Whether an activity indicator installed by `startActivityIndicator` is currently
    /// present — as a navigation-bar item or as the centered subview fallback.
    public var isShowingActivityIndicator: Bool {
        let inBar = navigationItem.rightBarButtonItems?.contains { $0.customView is UIActivityIndicatorView } ?? false
        let inView = isViewLoaded && view.subviews.contains { $0 is UIActivityIndicatorView }
        return inBar || inView
    }

    /// The state-driven counterpart of `startActivityIndicator` / `stopActivityIndicator`.
    ///
    /// Safe to call on every pass of `updateContent()`: it only starts or stops when
    /// `visible` differs from what is already installed, so an `isLoading` flag can be
    /// mirrored directly without bookkeeping in the controller.
    /// - Parameter visible: `true` to show the indicator, `false` to remove it.
    public func setActivityIndicator(visible: Bool) {
        guard visible != isShowingActivityIndicator else { return }
        visible ? startActivityIndicator() : stopActivityIndicator()
    }
}
