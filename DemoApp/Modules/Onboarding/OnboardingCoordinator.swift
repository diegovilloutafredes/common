//
//  OnboardingCoordinator.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - OnboardingCoordinator

final class OnboardingCoordinator: BaseCoordinator {
    override func start() {
        let vc = OnboardingWireframe.createModule(
            onRequested: { [weak self] request in
                guard let self else { return }
                switch request {
                // Abandonment: popping the entry screen is all it takes. BaseCoordinator cancels this flow when the
                // screen leaves the stack, and the parent's onPerformed doesn't run.
                case .skip: pop()
                }
            },
            onPerformed: { [weak self] result in
                guard let self else { return }
                switch result {
                // Success: finish() fires the parent's onPerformed once, and the parent pops this screen there.
                case .begin: finish()
                }
            }
        )
        push(vc)
    }
}
