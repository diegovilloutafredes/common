//
//  SheetChildCoordinator.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - SheetChildCoordinator

/// A child flow in a sheet. The hub starts it with `presentChild` on a navigation controller of its own, which becomes
/// the sheet: swiping the sheet down cancels the flow, and finishing it dismisses the sheet before the hub's
/// `onPerformed` runs, so neither side dismisses anything.
final class SheetChildCoordinator: BaseCoordinator {
    private let onEvent: Handler<CoordinatorEvent>

    init(
        navigationController: UINavigationController,
        onEvent: @escaping Handler<CoordinatorEvent>,
        onPerformed: Handler<Coordinator>? = nil
    ) {
        self.onEvent = onEvent
        super.init(navigationController: navigationController, onPerformed: onPerformed)
    }

    /// Runs before the sheet is presented: it sets the flow's first screen and styles the sheet.
    override func start() {
        set(screen(depth: 1))
        navigationController.sheetPresentationController?
            .detents([.medium(), .large()])
            .prefersGrabberVisible(true)
        onEvent(CoordinatorEvent(icon: "🚀", message: "Sheet flow started", delta: +1))
    }

    override func finish() {
        onEvent(CoordinatorEvent(icon: "✅", message: "Sheet flow finished", delta: -1))
        super.finish()
    }

    override func cancel() {
        onEvent(CoordinatorEvent(icon: "❌", message: "Sheet flow cancelled", delta: -1))
        super.cancel()
    }

    private func screen(depth: Int) -> UIViewController {
        ChildFlowViewController(
            depth: depth,
            maxDepth: 2,
            onRequested: { [weak self] request in
                guard let self else { return }
                switch request {
                case .goDeeper: push(screen(depth: depth + 1))
                case .abortAll: cancel()
                }
            },
            onPerformed: { [weak self] result in
                guard let self else { return }
                switch result {
                case .complete: finish()
                }
            }
        )
    }
}
