//
//  AuthWireframe.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - AuthWireframe
enum AuthWireframe {
    @MainActor static func createModule() -> UIViewController {
        let viewModel = AuthViewModel()
        return AuthViewController(viewModel: viewModel)
    }
}
