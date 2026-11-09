//
//  ListSectionHeaderView.swift
//  DemoApp
//

import Common
import UIKit

// MARK: - ListSectionHeaderViewModelProtocol
protocol ListSectionHeaderViewModelProtocol: ViewModel {
    var title: String { get }
}

// MARK: - ListSectionHeaderViewModel
final class ListSectionHeaderViewModel: ListSectionHeaderViewModelProtocol {
    let title: String
    init(title: String) { self.title = title }
}

// MARK: - ListSectionHeaderView
final class ListSectionHeaderView: BaseViewModelableReusableView<ListSectionHeaderViewModelProtocol> {

    private lazy var titleLabel = UILabel()
        .font(.boldSystemFont(ofSize: 12))
        .textColor(.secondaryLabel)
        .text("")

    @UIViewBuilder
    override var mainView: UIView {
        HStack(
            alignment: .center,
            margins: .init(top: 0, left: 20, bottom: 0, right: 16),
            spacing: 0
        ) {
            titleLabel
        }
        .backgroundColor(.systemGroupedBackground)
        .setConstraints { $0.snap(to: $1) }
    }

    override func updateContent() {
        titleLabel.text(viewModel?.title ?? "")
    }
}
