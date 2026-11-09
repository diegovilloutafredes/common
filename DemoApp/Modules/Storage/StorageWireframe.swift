//
//  StorageWireframe.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - StorageWireframe
enum StorageWireframe {
    @MainActor static func createModule() -> UIViewController {
        let viewModel = StorageViewModel()
        return StorageViewController(viewModel: viewModel)
    }
}
